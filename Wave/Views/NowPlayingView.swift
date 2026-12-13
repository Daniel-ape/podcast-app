import SwiftUI

struct NowPlayingView: View {
    @AppStorage("skipBack") private var skipBack = 15
    @AppStorage("skipForward") private var skipForward = 30
    @EnvironmentObject var player: Player
    @EnvironmentObject var library: Library
    @EnvironmentObject var clock: PlaybackClock
    @EnvironmentObject var catalog: CatalogService
    @ObservedObject private var cast = CastManager.shared
    @Environment(\.dismiss) private var dismiss
    var onOpenQueue: () -> Void = {}
    @State private var scrub: Double = 0
    @State private var backTaps = 0
    @State private var fwdTaps = 0
    @State private var showSpeed = false
    @State private var showSleep = false
    @State private var showChapters = false
    @State private var showInfo = false

    var body: some View {
        Group {
            if let e = player.current {
                content(e)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .presentationDragIndicator(.hidden)
        .onDisappear { player.isScrubbing = false }
        .sheet(isPresented: $showSpeed) { SpeedSheet().presentationDetents([.height(330)]) }
        .sheet(isPresented: $showSleep) { SleepSheet().presentationDetents([.height(470)]) }
        .sheet(isPresented: $showChapters) {
            if let e = player.current {
                ChapterSheet(chapters: chapters(for: e), current: e.id)
                    .presentationDetents([.medium, .large])
            }
        }
        .sheet(isPresented: $showInfo) {
            if let e = player.current {
                EpisodeInfoSheet(episode: e).presentationDetents([.medium, .large])
            }
        }
        .task(id: player.current?.podcastFeed) {
            // Kapitlen behövs för ljudböcker: hämta flödet om det inte redan finns
            guard let e = player.current, library.episodesByFeed[e.podcastFeed] == nil,
                  let p = podcast(for: e) else { return }
            await library.refresh(p)
        }
        .onAppear {
            if Shot.screen == "playerspeed" { showSpeed = true }
        }
    }

    private func podcast(for e: Episode) -> Podcast? {
        library.subscriptions.first { $0.feedURL == e.podcastFeed } ?? catalog.all.first { $0.feedURL == e.podcastFeed }
    }

    private func isBook(_ e: Episode) -> Bool { podcast(for: e)?.isAudiobook == true }

    /// Ljudbokens kapitel i ordning från början
    private func chapters(for e: Episode) -> [Episode] {
        guard isBook(e), let eps = library.episodesByFeed[e.podcastFeed] else { return [] }
        return Array(eps.reversed())
    }

    /// Det som spelas efter det här: först kön, sedan nästa kapitel i boken
    private func nextUp(_ e: Episode) -> (episode: Episode, label: String)? {
        if let q = library.queue.first { return (q, "Härnäst i kön") }
        let ch = chapters(for: e)
        if let i = ch.firstIndex(where: { $0.id == e.id }), i + 1 < ch.count { return (ch[i + 1], "Nästa kapitel") }
        return nil
    }

    @ViewBuilder
    private func content(_ e: Episode) -> some View {
        let total = max(player.duration, clock.time, 1)
        let shownTime = player.isScrubbing ? scrub : clock.time

        GeometryReader { geo in
            let artSize = min(geo.size.width - 52, geo.size.height * (geo.size.height < 700 ? 0.32 : 0.40), 360)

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
                        if let device = cast.deviceName {
                            Label(device, systemImage: "tv.and.mediabox")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                        } else {
                            Text("SPELAS FRÅN")
                                .font(.caption2.weight(.bold))
                                .tracking(1)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        Text(e.podcastTitle)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                    }
                    Spacer()
                    CastButton()
                        .frame(width: 24, height: 24)
                        .frame(width: 44, height: 44)
                        .glassCircle(active: cast.isConnected)
                        .accessibilityLabel("Chromecast")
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
                        MarqueeText(text: e.title, font: .title2.weight(.heavy))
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

                    // Kapitel för ljudböcker, annars info om avsnittet
                    HStack(spacing: 8) {
                        let ch = chapters(for: e)
                        if let i = ch.firstIndex(where: { $0.id == e.id }) {
                            Button { showChapters = true } label: {
                                Chip(icon: "list.number", text: I18n.t("Kapitel \(i + 1) av \(ch.count)"))
                            }
                        }
                        if !(e.summary ?? "").isEmpty || ch.isEmpty {
                            Button { showInfo = true } label: {
                                Chip(icon: "info.circle", text: I18n.t("Om avsnittet"))
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.top, 10)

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
                            if player.duration > 0 {
                                Text("\(Int((min(shownTime, total) / total * 100).rounded())) %")
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                            Spacer()
                            Text("-" + max(0, player.duration - shownTime).clock)
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                    }
                    .padding(.top, 14)

                    HStack(spacing: 30) {
                        Button { player.skip(-Double(skipBack)); backTaps += 1 } label: {
                            Image(systemName: "gobackward.\(skipBack)").font(.system(size: 36, weight: .medium))
                                .symbolEffect(.bounce, value: backTaps)
                                .frame(width: 70, height: 70)
                                .contentShape(Circle())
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
                            Image(systemName: "goforward.\(skipForward)").font(.system(size: 36, weight: .medium))
                                .symbolEffect(.bounce, value: fwdTaps)
                                .frame(width: 70, height: 70)
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("Framåt \(skipForward) sekunder")
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.top, 16)
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 10)

                // Nästa avsnitt i kön eller nästa kapitel
                if let next = nextUp(e) {
                    Button {
                        if library.queue.first?.id == next.episode.id { onOpenQueue() } else { player.play(next.episode) }
                    } label: {
                        HStack(spacing: 10) {
                            Artwork(url: next.episode.artworkURL, size: 34, radius: 6)
                            VStack(alignment: .leading, spacing: 1) {
                                Tx(next.label)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Theme.accent)
                                Text(next.episode.title)
                                    .font(.footnote.weight(.semibold))
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.horizontal, 22)
                    .padding(.bottom, 10)
                }

                // Nedersta raden: hastighet, sovtimer, kö
                HStack {
                    Button { showSpeed = true } label: {
                        BottomItem(title: "Hastighet", active: abs(player.rate - 1) > 0.01) {
                            Text(rateText(Double(player.rate))).font(.subheadline.weight(.heavy))
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .buttonStyle(PressableStyle())
                    Spacer()
                    Button { showSleep = true } label: {
                        BottomItem(title: "Sovtimer", active: sleepActive) {
                            if player.sleepAtEpisodeEnd {
                                Tx("Slut").font(.subheadline.weight(.heavy))
                            } else if let end = player.sleepEnd {
                                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                    Text(max(0, end.timeIntervalSince(ctx.date)).clock)
                                        .font(.caption.weight(.heavy).monospacedDigit())
                                        .minimumScaleFactor(0.6)
                                }
                            } else {
                                Image(systemName: "moon.zzz").font(.headline)
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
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
                Color(red: 0.06, green: 0.06, blue: 0.09)
                BlurredArtwork(url: e.artworkURL, blur: 80, brightness: -0.3)
                    .opacity(0.75)
                // Omslagets egen färg uppifrån, mörkare nedåt så knapparna syns
                LinearGradient(colors: [(player.artTint ?? Theme.navy).opacity(0.85),
                                        (player.artTint ?? Theme.navy).opacity(0.45),
                                        Color.black.opacity(0.8)],
                               startPoint: .top, endPoint: .bottom)
            }
            .animation(.easeInOut(duration: 0.6), value: player.artTint)
            .ignoresSafeArea()
        }
    }

    private var sleepActive: Bool {
        player.sleepEnd != nil || player.sleepAtEpisodeEnd
    }

    private func rateText(_ r: Double) -> String { Self.rateText(r) }

    static func rateText(_ r: Double) -> String {
        String(format: "%g×", (r * 100).rounded() / 100).replacingOccurrences(of: ".", with: ",")
    }
}

/// Liten rundad knapp under titeln (kapitel, om avsnittet)
private struct Chip: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.caption.weight(.bold))
            Text(verbatim: text).font(.footnote.weight(.semibold)).lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.12), in: Capsule())
    }
}

/// En rad text som sakta rullar i sidled om den inte får plats
struct MarqueeText: View {
    let text: String
    var font: Font = .title3.weight(.heavy)
    @State private var textWidth: CGFloat = 0
    @State private var go = false
    private let gap: CGFloat = 48

    var body: some View {
        Text(verbatim: text).font(font).lineLimit(1).hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { g in
                    let over = textWidth > g.size.width + 1
                    HStack(spacing: gap) {
                        Text(verbatim: text).font(font).fixedSize()
                            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { textWidth = $0 }
                        if over { Text(verbatim: text).font(font).fixedSize() }
                    }
                    .offset(x: over && go ? -(textWidth + gap) : 0)
                    .animation(over && go ? Animation.linear(duration: Double(textWidth + gap) / 28).delay(2.5).repeatForever(autoreverses: false) : nil,
                               value: go)
                    .frame(width: g.size.width, alignment: over ? .leading : .center)
                    .mask {
                        if over {
                            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.04),
                                                   .init(color: .black, location: 0.92), .init(color: .clear, location: 1)],
                                           startPoint: .leading, endPoint: .trailing)
                        } else {
                            Color.black
                        }
                    }
                }
            }
            .id(text)
            .task(id: text) {
                go = false
                try? await Task.sleep(for: .milliseconds(400))
                go = true
            }
            .accessibilityLabel(Text(verbatim: text))
    }
}

/// Hastighet: reglage och snabbval
private struct SpeedSheet: View {
    @EnvironmentObject var player: Player
    private let presets: [Double] = [0.8, 1.0, 1.2, 1.5, 1.75, 2.0]

    var body: some View {
        let rate = Double(player.rate)
        VStack(spacing: 18) {
            Tx("Hastighet").font(.headline)
            Text(NowPlayingView.rateText(rate))
                .font(.system(size: 44, weight: .heavy).monospacedDigit())
                .foregroundStyle(Theme.accent)
                .contentTransition(.numericText())
                .animation(.snappy, value: rate)
            HStack(spacing: 12) {
                Button { change(-0.05) } label: { Image(systemName: "minus").font(.headline).frame(width: 40, height: 40).glassCircle() }
                Slider(value: Binding(get: { rate }, set: { player.setRate(Float(($0 * 20).rounded() / 20)) }), in: 0.5...3.0)
                    .tint(Theme.accent)
                Button { change(0.05) } label: { Image(systemName: "plus").font(.headline).frame(width: 40, height: 40).glassCircle() }
            }
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { r in
                    let on = abs(rate - r) < 0.01
                    Button { player.setRate(Float(r)) } label: {
                        Text(NowPlayingView.rateText(r))
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(on ? Theme.onAccent : .white)
                            .background(on ? Theme.accent : Color.white.opacity(0.1), in: Capsule())
                    }
                }
            }
            .buttonStyle(PressableStyle())
        }
        .padding(22)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
        .presentationBackground(Theme.card)
        .sensoryFeedback(.selection, trigger: player.rate)
    }

    private func change(_ d: Double) {
        let r = min(3, max(0.5, ((Double(player.rate) + d) * 20).rounded() / 20))
        player.setRate(Float(r))
    }
}

/// Sovtimer: tydliga val och nedräkning medan den är på
private struct SleepSheet: View {
    @EnvironmentObject var player: Player
    @Environment(\.dismiss) private var dismiss
    private let minutes = [5, 10, 15, 30, 45, 60, 90]

    var body: some View {
        VStack(spacing: 14) {
            Tx("Sovtimer").font(.headline)
            Group {
                if let end = player.sleepEnd {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        VStack(spacing: 2) {
                            Text(max(0, end.timeIntervalSince(ctx.date)).clock)
                                .font(.system(size: 40, weight: .heavy).monospacedDigit())
                                .foregroundStyle(Theme.accent)
                            Tx("Ljudet stängs av när tiden är slut").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                } else if player.sleepAtEpisodeEnd {
                    VStack(spacing: 2) {
                        Image(systemName: "moon.zzz.fill").font(.system(size: 34)).foregroundStyle(Theme.accent)
                        Tx("Stannar när avsnittet tar slut").font(.footnote).foregroundStyle(Theme.secondary)
                    }
                } else {
                    VStack(spacing: 2) {
                        Image(systemName: "moon.zzz").font(.system(size: 34)).foregroundStyle(.white.opacity(0.6))
                        Tx("Välj när ljudet ska stängas av").font(.footnote).foregroundStyle(Theme.secondary)
                    }
                }
            }
            .frame(height: 70)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(minutes, id: \.self) { m in
                    Button { player.setSleep(minutes: m); dismiss() } label: {
                        option(I18n.t("\(m) min"), on: false)
                    }
                }
                Button { player.setSleepAtEpisodeEnd(); dismiss() } label: {
                    option(I18n.t("Avsnittets slut"), on: player.sleepAtEpisodeEnd)
                }
            }
            if player.sleepEnd != nil || player.sleepAtEpisodeEnd {
                Button(role: .destructive) { player.setSleep(minutes: nil) } label: {
                    Tx("Stäng av sovtimern")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.red.opacity(0.18), in: Capsule())
                        .foregroundStyle(Color.red)
                }
            }
        }
        .buttonStyle(PressableStyle())
        .padding(22)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
        .presentationBackground(Theme.card)
    }

    private func option(_ text: String, on: Bool) -> some View {
        Text(verbatim: text)
            .font(.subheadline.weight(.bold))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 4)
            .foregroundStyle(on ? Theme.onAccent : .white)
            .background(on ? Theme.accent : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Ljudbokens kapitel: tryck för att hoppa till ett kapitel
private struct ChapterSheet: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var library: Library
    @Environment(\.dismiss) private var dismiss
    let chapters: [Episode]
    let current: String

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    ForEach(Array(chapters.enumerated()), id: \.element.id) { i, ch in
                        Button {
                            player.play(ch)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(i + 1)")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(ch.id == current ? Theme.accent : Theme.secondary)
                                    .frame(width: 30, alignment: .trailing)
                                Text(Episode.shortTitle(ch.title, podcast: ch.podcastTitle))
                                    .font(.subheadline.weight(ch.id == current ? .bold : .regular))
                                    .foregroundStyle(ch.id == current ? Theme.accent : (library.isPlayed(ch) ? Theme.secondary : .white))
                                    .lineLimit(2)
                                Spacer(minLength: 0)
                                if ch.id == current {
                                    Image(systemName: "waveform").foregroundStyle(Theme.accent)
                                        .symbolEffect(.variableColor.iterative, isActive: player.isPlaying)
                                } else if library.isPlayed(ch) {
                                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Theme.secondary)
                                }
                            }
                        }
                        .id(ch.id)
                        .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .onAppear { proxy.scrollTo(current, anchor: .center) }
            }
            .navigationTitle(Tx("Kapitel"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Tx("Klar") }
                }
            }
        }
        .presentationBackground(Theme.card)
    }
}

/// Avsnittets beskrivning direkt i spelaren
private struct EpisodeInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    let episode: Episode

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(episode.title).font(.title3.weight(.heavy))
                    Text([episode.pubDate?.episodeLabel ?? "", episode.duration?.shortDuration ?? ""]
                            .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                    Text(linkified((episode.summary ?? "").isEmpty ? I18n.t("Ingen beskrivning.") : (episode.summary ?? "")))
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.9))
                        .tint(Theme.accent)
                        .textSelection(.enabled)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .navigationTitle(Tx("Om avsnittet"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Tx("Klar") }
                }
            }
        }
        .foregroundStyle(.white)
        .presentationBackground(Theme.card)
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
            Tx(title)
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
