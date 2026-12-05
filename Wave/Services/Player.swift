import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

@MainActor
final class Player: ObservableObject {
    @Published private(set) var current: Episode?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var rate: Float = 1.0
    @Published private(set) var sleepEnd: Date?
    @Published private(set) var sleepAtEpisodeEnd = false
    @Published var isScrubbing = false

    private let player = AVPlayer()
    private let library: Library
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var controlObserver: NSKeyValueObservation?
    private var lastSaved = Date.distantPast
    private var lastTick: Date?
    private var artworkImage: UIImage?

    static var skipBack: Double {
        let v = UserDefaults.standard.integer(forKey: "skipBack")
        return Double(v > 0 ? v : 15)
    }

    static var skipForward: Double {
        let v = UserDefaults.standard.integer(forKey: "skipForward")
        return Double(v > 0 ? v : 30)
    }

    static var autoNext: Bool {
        UserDefaults.standard.object(forKey: "autoNext") as? Bool ?? true
    }

    /// Uppdaterar hopp-knapparna på låsskärmen efter inställningarna
    func applySkipIntervals() {
        let c = MPRemoteCommandCenter.shared()
        c.skipForwardCommand.preferredIntervals = [NSNumber(value: Player.skipForward)]
        c.skipBackwardCommand.preferredIntervals = [NSNumber(value: Player.skipBack)]
    }

    var fraction: Double {
        duration > 0 ? min(1, max(0, currentTime / duration)) : 0
    }

    init(library: Library) {
        self.library = library
        let savedRate = UserDefaults.standard.float(forKey: "rate")
        rate = savedRate > 0 ? savedRate : 1.0

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            let seconds = time.seconds
            guard let self else { return }
            Task { @MainActor in self.tick(seconds) }
        }

        controlObserver = player.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
            let playing = p.timeControlStatus != .paused
            guard let self else { return }
            Task { @MainActor in self.syncPlaying(playing) }
        }

        _ = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.finished() }
        }

        configureRemote()

        if let data = UserDefaults.standard.data(forKey: "current"),
           let e = try? JSONDecoder().decode(Episode.self, from: data) {
            load(e, autoplay: false)
        }
    }

    // MARK: Styrning

    func play(_ e: Episode) {
        if current?.id == e.id {
            play()
            return
        }
        saveProgress()
        load(e, autoplay: true)
    }

    func play() {
        guard current != nil else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.playImmediately(atRate: rate)
        isPlaying = true
        updateNowPlaying()
    }

    func pause() {
        player.pause()
        isPlaying = false
        saveProgress()
        updateNowPlaying()
    }

    func toggle() {
        isPlaying ? pause() : play()
    }

    func skip(_ seconds: Double) {
        var target = currentTime + seconds
        if duration > 0 { target = min(target, duration - 1) }
        seek(to: max(0, target))
    }

    func seek(to t: Double) {
        currentTime = t
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
        if let e = current { library.setProgress(t, for: e) }
        updateNowPlaying()
    }

    func stopAndClear() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        current = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        UserDefaults.standard.removeObject(forKey: "current")
        updateNowPlaying()
    }

    func setRate(_ r: Float) {
        rate = r
        UserDefaults.standard.set(r, forKey: "rate")
        if isPlaying { player.playImmediately(atRate: r) }
        updateNowPlaying()
    }

    func setSleep(minutes: Int?) {
        sleepAtEpisodeEnd = false
        if let m = minutes {
            sleepEnd = Date().addingTimeInterval(Double(m) * 60)
        } else {
            sleepEnd = nil
        }
    }

    func setSleepAtEpisodeEnd() {
        sleepEnd = nil
        sleepAtEpisodeEnd = true
    }

    // MARK: Internt

    private func load(_ e: Episode, autoplay: Bool) {
        guard let url = library.localURL(for: e) ?? URL(string: e.audioURL) else { return }
        current = e
        library.dequeue(e)

        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        duration = e.duration ?? 0
        var start = library.isPlayed(e) ? 0 : library.position(for: e)
        if start == 0, let intro = library.introSkip[e.podcastFeed], intro > 0 {
            start = Double(intro)
        }
        currentTime = start
        if start > 0 {
            player.seek(to: CMTime(seconds: start, preferredTimescale: 600))
        }
        library.addToHistory(e)

        statusObserver = item.observe(\.status, options: [.new]) { [weak self] it, _ in
            guard it.status == .readyToPlay else { return }
            let d = it.duration.seconds
            guard let self, d.isFinite, d > 0 else { return }
            Task { @MainActor in
                self.duration = d
                self.updateNowPlaying()
            }
        }

        if let data = try? JSONEncoder().encode(e) {
            UserDefaults.standard.set(data, forKey: "current")
        }

        artworkImage = nil
        loadArtwork(e)

        if autoplay { play() } else { updateNowPlaying() }
    }

    private func tick(_ t: Double) {
        guard t.isFinite, !isScrubbing, current != nil else { return }
        let now = Date()
        if isPlaying, let last = lastTick {
            let dt = now.timeIntervalSince(last)
            if dt > 0 && dt < 3 { library.addListened(dt) }
        }
        lastTick = isPlaying ? now : nil
        currentTime = t
        if let e = current, Date().timeIntervalSince(lastSaved) > 5 {
            lastSaved = Date()
            library.setProgress(t, for: e, persist: true)
        }
        if let end = sleepEnd, Date() >= end {
            sleepEnd = nil
            pause()
        }
    }

    private func syncPlaying(_ playing: Bool) {
        // Fångar pauser som systemet gör (t.ex. hörlurar ur, samtal)
        if !playing && isPlaying {
            isPlaying = false
            saveProgress()
            updateNowPlaying()
        }
    }

    private func finished() {
        guard let e = current else { return }
        library.markFinished(e)
        if UserDefaults.standard.bool(forKey: "deleteAfterPlay"), library.isDownloaded(e) {
            library.deleteDownload(e)
        }
        if sleepAtEpisodeEnd {
            sleepAtEpisodeEnd = false
            isPlaying = false
            updateNowPlaying()
            return
        }
        if Player.autoNext, let next = library.popNext() {
            load(next, autoplay: true)
        } else {
            isPlaying = false
            currentTime = 0
            updateNowPlaying()
        }
    }

    private func saveProgress() {
        if let e = current, currentTime > 0 {
            library.setProgress(currentTime, for: e, persist: true)
        }
    }

    private func loadArtwork(_ e: Episode) {
        guard let s = e.artworkURL, let url = URL(string: s) else { return }
        Task {
            guard let result = try? await URLSession.shared.data(from: url),
                  let img = UIImage(data: result.0) else { return }
            if self.current?.id == e.id {
                self.artworkImage = img
                self.updateNowPlaying()
            }
        }
    }

    nonisolated private static func makeArtwork(_ img: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: img.size) { _ in img }
    }

    private func updateNowPlaying() {
        guard let e = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: e.title,
            MPMediaItemPropertyArtist: e.podcastTitle,
            MPMediaItemPropertyAlbumTitle: e.podcastTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(rate)
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        if let img = artworkImage { info[MPMediaItemPropertyArtwork] = Player.makeArtwork(img) }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func configureRemote() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.play() }
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.pause() }
            return .success
        }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.toggle() }
            return .success
        }
        c.skipForwardCommand.preferredIntervals = [NSNumber(value: Player.skipForward)]
        c.skipForwardCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.skip(Player.skipForward) }
            return .success
        }
        c.skipBackwardCommand.preferredIntervals = [NSNumber(value: Player.skipBack)]
        c.skipBackwardCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { @MainActor in self.skip(-Player.skipBack) }
            return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let ev = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let t = ev.positionTime
            guard let self else { return .commandFailed }
            Task { @MainActor in self.seek(to: t) }
            return .success
        }
        c.nextTrackCommand.isEnabled = false
        c.previousTrackCommand.isEnabled = false
    }
}
