import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

/// Uppspelningstiden för sig, så bara tidslinjer och förloppsringar uppdateras varje halv sekund
@MainActor
final class PlaybackClock: ObservableObject {
    @Published var time: Double = 0
}

@MainActor
final class Player: ObservableObject {
    @Published private(set) var current: Episode?
    @Published private(set) var isPlaying = false
    /// Uppdateras två gånger i sekunden. Inte @Published, så hela appen ritas inte om hela tiden;
    /// bara vyer som visar tiden lyssnar på `clock`.
    private(set) var currentTime: Double = 0 {
        didSet { clock.time = currentTime }
    }
    let clock = PlaybackClock()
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
    private var rateObserver: NSKeyValueObservation?
    @Published private(set) var isBuffering = false
    @Published var errorMessage: String?
    private var lastSaved = Date.distantPast
    /// Satt medan ett hopp pågår, så gamla tider från spelaren inte flyttar tillbaka förloppsraden
    private var seekTarget: Double?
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

        // Läser alltid spelarens verkliga läge, så knapparna aldrig visar fel
        controlObserver = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.syncFromPlayer() }
        }
        rateObserver = player.observe(\.rate, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.syncFromPlayer() }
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

    /// Skickas när spelaren ska öppnas (glider upp nerifrån)
    static let openPlayer = Notification.Name("athenaOpenPlayer")

    /// Spelar avsnittet (om det inte redan är igång) och öppnar spelaren
    func playAndOpen(_ e: Episode) {
        if current?.id != e.id { play(e) }
        NotificationCenter.default.post(name: Self.openPlayer, object: nil)
    }

    func play(_ e: Episode) {
        if current?.id == e.id {
            play()
            return
        }
        saveProgress()
        load(e, autoplay: true)
    }

    func play() {
        guard let e = current else { return }
        // Om spelaren tömts (t.ex. efter fel eller slut) laddas avsnittet igen
        if player.currentItem == nil || player.currentItem?.status == .failed {
            load(e, autoplay: true)
            return
        }
        if duration > 0 && currentTime >= duration - 1 {
            player.seek(to: .zero)
            currentTime = 0
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.playImmediately(atRate: rate)
        isPlaying = true
        updateNowPlaying()
    }

    func pause() {
        player.pause()
        isPlaying = false
        isBuffering = false
        saveProgress()
        updateNowPlaying()
    }

    func toggle() {
        isPlaying ? pause() : play()
    }

    func skip(_ seconds: Double) {
        // Flera snabba tryck räknas från dit förra hoppet ska, inte från gammal tid
        let base = seekTarget ?? currentTime
        var target = base + seconds
        let real = knownDuration
        if real > 0 { target = min(target, real - 1) }
        seek(to: max(0, target))
    }

    private func reload(at t: Double) {
        guard let e = current else { return }
        let wasPlaying = isPlaying
        library.setProgress(t, for: e, persist: true)
        load(e, autoplay: wasPlaying)
    }

    /// Längden enligt själva ljudfilen (flödets uppgift kan vara fel)
    private var knownDuration: Double {
        let d = player.currentItem?.duration.seconds ?? .nan
        return d.isFinite && d > 0 ? d : 0
    }

    func seek(to t: Double) {
        let target = max(0, t)
        currentTime = target
        if let e = current { library.setProgress(target, for: e) }
        guard player.currentItem != nil else { updateNowPlaying(); return }
        seekTarget = target
        let tol = CMTime(seconds: 0.5, preferredTimescale: 600)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: tol, toleranceAfter: tol) { [weak self] finished in
            Task { @MainActor in
                // Bara det senaste hoppet släpper spärren
                guard let self, self.seekTarget == target else { return }
                self.seekTarget = nil
                if !finished {
                    // Vissa servrar klarar inte hopp i en pågående ström: ladda om avsnittet på rätt ställe
                    self.reload(at: target)
                    return
                }
                self.updateNowPlaying()
            }
        }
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
        seekTarget = nil
        player.pause()
        isPlaying = false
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
            let failed = it.status == .failed
            let d = it.duration.seconds
            Task { @MainActor in
                guard let self, self.player.currentItem === it else { return }
                if failed {
                    self.player.pause()
                    self.isPlaying = false
                    self.isBuffering = false
                    self.errorMessage = "Avsnittet kunde inte spelas. Kontrollera anslutningen."
                    self.updateNowPlaying()
                } else if d.isFinite, d > 0 {
                    self.duration = d
                    self.updateNowPlaying()
                }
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
        guard t.isFinite, !isScrubbing, seekTarget == nil, current != nil else { return }
        // Innan avsnittet laddats rapporterar spelaren 0 – det ska inte skriva över var man var
        guard player.currentItem?.status == .readyToPlay else { return }
        if t < 0.5 && currentTime > 5 && player.timeControlStatus != .playing { return }
        let now = Date()
        if isPlaying, let last = lastTick {
            let dt = now.timeIntervalSince(last)
            if dt > 0 && dt < 3 { library.addListened(dt) }
        }
        lastTick = isPlaying ? now : nil
        currentTime = t
        refreshDuration()
        if let e = current, Date().timeIntervalSince(lastSaved) > 5 {
            lastSaved = Date()
            library.setProgress(t, for: e, persist: true, notify: false)
        }
        if let end = sleepEnd, Date() >= end {
            sleepEnd = nil
            pause()
        }
    }

    /// Vissa poddfiler talar inte om sin längd direkt (eller anger fel längd i flödet).
    /// Läser därför längden från spelaren hela tiden, så förloppsraden aldrig står på noll.
    private func refreshDuration() {
        guard let item = player.currentItem else { return }
        var d = item.duration.seconds
        if !d.isFinite || d <= 0, let range = item.seekableTimeRanges.last?.timeRangeValue {
            let end = CMTimeGetSeconds(CMTimeRangeGetEnd(range))
            if end.isFinite { d = end }
        }
        if d.isFinite, d > 1, abs(d - duration) > 1 {
            duration = d
            updateNowPlaying()
        }
    }

    private func syncFromPlayer() {
        guard player.currentItem != nil else { return }
        let status = player.timeControlStatus
        let playing = player.rate != 0 && status != .paused
        isBuffering = status == .waitingToPlayAtSpecifiedRate
        if playing != isPlaying {
            isPlaying = playing
            if !playing { saveProgress() }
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
