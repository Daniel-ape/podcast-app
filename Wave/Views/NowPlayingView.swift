import SwiftUI

struct NowPlayingView: View {
    @AppStorage("skipBack") private var skipBack = 15
    @AppStorage("skipForward") private var skipForward = 30
    @EnvironmentObject var player: Player
    @EnvironmentObject var library: Library
    @EnvironmentObject var clock: PlaybackClock
    @Environment(\.dismiss) private var dismiss
    @State private var dragY: CGFloat = 0
    var onOpenQueue: () -> Void = {}
    @State private var scrub: Double = 0
    @State private var backTaps = 0
    @State private var fwdTaps = 0

    private let rates: [Double] = [1.0, 1.2, 1.5, 1.75, 2.0, 0.8]
    private let sleepOptions: [Int] = [15, 30, 60]

    var body: some View {
        Group {
            if let e = player.current {
                content(e)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .presentationDragIndicator(.hidden)
        // Helskärm: dra nedåt för att stänga
        .offset(y: dragY)
        .simultaneousGesture(
            DragGesture(minimumDistance: 20)
                .onChanged { v in
                    if v.translation.height > 0 && abs(v.translation.height) > abs(v.translation.width) {
                        dragY = v.translation.height
                    }
                }
                .onEnded { v in
                    if v.translation.height > 140 || v.predictedEndTranslation.height > 400 {
                        dismiss()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { dragY = 0 }
                    }
                }
        )
        .onDisappear { player.isScrubbing = false }
    }

    @ViewBuilder
    private func content(_ e: Episode) -> some View {
        let total = max(player.duration, clock.time, 1)
        let shownTime = player.isScrubbing ? scrub : clock.time

        GeometryReader { geo in
            let artSize = min(geo.size.width - 52, geo.size.height * (geo.size.height < 700 ? 0.38 : 0.46), 360)

            VStack(spacing: 0) {
                // Översta raden
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down")
                            .font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .glassCircle()
                    }
                    .accessibilityLabel("Stäng spelaren")
                    Spacer()
                    VStack(spacing: 1) {
                        Text("SPELAS FRÅN")
                            .font(.caption2.weight(.bold))
                            .tracking(1)
                            .foregroundStyle(.white.opacity(0.7))
                        Text(e.podcastTitle)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                    }
                    Spacer()
                    EpisodeMenu(episode: e, color: .white)
                        .frame(width: 44, height: 44)
                        .glassCircle()
                }
                .padding(.horizontal, 10)
                .padding(.top, 8)

                // Omslaget fyller ytan ovanför kontrollerna
                Spacer(minLength: 10)
                Artwork(url: e.artworkURL, size: artSize, radius: 14)
                    .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 18)
                    .scaleEffect(player.isPlaying ? 1 : 0.88)
                    .animation(.spring(response: 0.45, dampingFraction: 0.72), value: player.isPlaying)
                Spacer(minLength: 10)

                // Titel, tidslinje och knappar nere vid bottenraden
                VStack(spacing: 0) {
                    HStack(alignment: .center, spacing: 8) {
                    Button {
                        library.toggleSaved(e)
                    } label: {
                        Image(systemName: library.isSaved(e) ? "heart.fill" : "heart")
                            .contentTransition(.symbolEffect(.replace))
                            .symbolEffect(.bounce, value: library.isSaved(e))
                            .font(.title3)
                            .foregroundStyle(library.isSaved(e) ? Theme.accent : Color.white)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressableStyle())
                    .sensoryFeedback(.success, trigger: library.isSaved(e))
                    .accessibilityLabel(library.isSaved(e) ? "Ta bort från sparade" : "Spara avsnitt")
                    VStack(spacing: 4) {
                        Text(e.title)
                            .font(.title3.weight(.heavy))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(e.podcastTitle)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    AirPlayButton()
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("AirPlay")
                    }

                    VStack(spacing: 4) {
                        Scrubber(
                            value: min(shownTime, total),
                            total: total,
                            onChanged: { v in
                                if !player.isScrubbing { player.isScrubbing = true }
                                scrub = v
                            },
                            onEnded: { v in
                                scrub = v
                                player.seek(to: v)
                                player.isScrubbing = false
                            }
                        )
                        HStack {
                            Text(shownTime.clock)
                            Spacer()
                            Text("-" + max(0, player.duration - shownTime).clock)
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                    }
                    .padding(.top, 20)

                    HStack(spacing: 34) {
                        Button { player.skip(-Double(skipBack)); backTaps += 1 } label: {
                            Image(systemName: "gobackward.\(skipBack)").font(.system(size: 30, weight: .medium))
                                .symbolEffect(.bounce, value: backTaps)
                                .frame(width: 56, height: 56)
                        }
                        .accessibilityLabel("Bakåt \(skipBack) sekunder")
                        Button { player.toggle() } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .contentTransition(.symbolEffect(.replace))
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(Theme.bg)
                                .frame(width: 76, height: 76)
                                .background(Color.white, in: Circle())
                        }
                        .sensoryFeedback(.impact(weight: .medium), trigger: player.isPlaying)
                        .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
                        Button { player.skip(Double(skipForward)); fwdTaps += 1 } label: {
                            Image(systemName: "goforward.\(skipForward)").font(.system(size: 30, weight: .medium))
                                .symbolEffect(.bounce, value: fwdTaps)
                                .frame(width: 56, height: 56)
                        }
                        .accessibilityLabel("Framåt \(skipForward) sekunder")
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.top, 16)
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 14)

                // Nedersta raden: hastighet, sovtimer, kö
                HStack {
                    Menu {
                        ForEach(rates, id: \.self) { r in
                            Button {
                                player.setRate(Float(r))
                            } label: {
                                if abs(Double(player.rate) - r) < 0.01 {
                                    Label(rateText(r), systemImage: "checkmark")
                                } else {
                                    Text(rateText(r))
                                }
                            }
                        }
                    } label: {
                        BottomItem(title: "Hastighet") {
                            Text(rateText(Double(player.rate))).font(.subheadline.weight(.heavy))
                        }
                    }
                    Spacer()
                    Menu {
                        Button("Av") { player.setSleep(minutes: nil) }
                        ForEach(sleepOptions, id: \.self) { m in
                            Button("\(m) min") { player.setSleep(minutes: m) }
                        }
                        Button("När avsnittet tar slut") { player.setSleepAtEpisodeEnd() }
                    } label: {
                        BottomItem(title: "Sovtimer", active: sleepActive) {
                            if let label = sleepShort {
                                Text(label).font(.subheadline.weight(.heavy))
                            } else {
                                Image(systemName: "moon.zzz").font(.headline)
                            }
                        }
                    }
                    Spacer()
                    Button {
                        if library.isDownloaded(e) { library.deleteDownload(e) } else { library.download(e) }
                    } label: {
                        BottomItem(title: library.isDownloaded(e) ? "Nedladdad" : "Ladda ner", active: library.isDownloaded(e)) {
                            if library.downloading.contains(e.id) {
                                ProgressView().controlSize(.small).tint(.white)
                            } else {
                                Image(systemName: library.isDownloaded(e) ? "arrow.down.circle.fill" : "arrow.down.circle")
                                    .font(.headline)
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
                    Spacer()
                    if let url = URL(string: e.audioURL) {
                        ShareLink(item: url, subject: Text(e.title), message: Text(e.podcastTitle + " – " + e.title)) {
                            BottomItem(title: "Dela") {
                                Image(systemName: "square.and.arrow.up").font(.headline)
                            }
                        }
                        .buttonStyle(PressableStyle())
                        Spacer()
                    }
                    Button {
                        onOpenQueue()
                    } label: {
                        BottomItem(title: "Kö") {
                            if library.queue.isEmpty {
                                Image(systemName: "list.bullet").font(.headline)
                            } else {
                                Text("\(library.queue.count)").font(.subheadline.weight(.heavy))
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(.white)
        .background {
            ZStack {
                Color(red: 0.08, green: 0.07, blue: 0.11)
                BlurredArtwork(url: e.artworkURL, blur: 70, brightness: -0.42)
            }
            .ignoresSafeArea()
        }
    }

    private var sleepActive: Bool {
        player.sleepEnd != nil || player.sleepAtEpisodeEnd
    }

    private var sleepShort: String? {
        if player.sleepAtEpisodeEnd { return "Slut" }
        if let end = player.sleepEnd {
            let m = max(1, Int(ceil(end.timeIntervalSinceNow / 60)))
            return "\(m) min"
        }
        return nil
    }

    private func rateText(_ r: Double) -> String {
        String(format: "%g×", r).replacingOccurrences(of: ".", with: ",")
    }
}

private struct BottomItem<Value: View>: View {
    let title: String
    var active = false
    @ViewBuilder var value: () -> Value

    var body: some View {
        VStack(spacing: 5) {
            value()
                .frame(width: 46, height: 46)
                .foregroundStyle(active ? Theme.accent : Color.white)
                .glassCircle(active: active)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(active ? Theme.accent : Color.white.opacity(0.75))
                .lineLimit(1)
        }
        .frame(minWidth: 56, minHeight: 66)
        .contentShape(Rectangle())
    }
}

/// Egen tidslinje: dra eller tryck var som helst för att hoppa dit
private struct Scrubber: View {
    let value: Double
    let total: Double
    var onChanged: (Double) -> Void
    var onEnded: (Double) -> Void
    @State private var dragging = false

    var body: some View {
        GeometryReader { g in
            let w = max(g.size.width, 1)
            let f = total > 0 ? min(1, max(0, value / total)) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22))
                    .frame(height: dragging ? 10 : 6)
                Capsule().fill(Color.white)
                    .frame(width: max(dragging ? 10 : 6, w * f), height: dragging ? 10 : 6)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if !dragging { withAnimation(.easeOut(duration: 0.15)) { dragging = true } }
                        onChanged(min(1, max(0, g.location.x / w)) * total)
                    }
                    .onEnded { g in
                        withAnimation(.easeOut(duration: 0.2)) { dragging = false }
                        onEnded(min(1, max(0, g.location.x / w)) * total)
                    }
            )
        }
        .frame(height: 30)
        .accessibilityElement()
        .accessibilityLabel("Tidslinje")
        .accessibilityValue("\(Int(value / 60)) minuter")
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: onEnded(min(total, value + 30))
            case .decrement: onEnded(max(0, value - 15))
            @unknown default: break
            }
        }
    }
}
