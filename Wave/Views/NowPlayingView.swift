import SwiftUI

struct NowPlayingView: View {
    /// Öppnar poddens eller bokens profil (spelaren stängs först)
    var onOpenPodcast: (Podcast) -> Void = { _ in }
    @AppStorage("skipBack") private var skipBack = 15
    @AppStorage("skipForward") private var skipForward = 30
    /// Spelarens stil: athena (som förut), apple (som Apple Music) eller spotify
    @AppStorage("playerStyle") private var playerStyle = "athena"
    @EnvironmentObject var player: Player
    @EnvironmentObject var library: Library
    @EnvironmentObject var clock: PlaybackClock
    @EnvironmentObject var catalog: CatalogService
    @ObservedObject private var cast = CastManager.shared
    @Environment(\.dismiss) private var dismiss
    var onOpenQueue: () -> Void = {}
    /// iPad: spelaren ligger i en panel till höger i stället för helskärm. Då stänger pilen panelen.
    var onClose: (() -> Void)? = nil
    @State private var scrub: Double = 0
    @State private var backTaps = 0
    @State private var fwdTaps = 0
    @State private var showSpeed = false
    @State private var showSleep = false
    @State private var showChapters = false
    @State private var showEpChapters = false
    /// Spotify-stilen: hela beskrivningen av avsnittet utfälld
    @State private var aboutExpanded = false

    var body: some View {
        Group {
            if let e = player.current {
                content(e)
            } else {
                Color.clear.onAppear { close() }
            }
        }
        .presentationDragIndicator(.hidden)
        .onDisappear { player.isScrubbing = false }
        .sheet(isPresented: $showSpeed) { SpeedSheet().presentationDetents([.height(500)]) }
        .sheet(isPresented: $showSleep) { SleepSheet().presentationDetents([.height(470)]) }
        .sheet(isPresented: $showEpChapters) {
            EpisodeChapterSheet().presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showChapters) {
            if let e = player.current {
                ChapterSheet(chapters: chapters(for: e), current: e.id)
                    .presentationDetents([.medium, .large])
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

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private func podcast(for e: Episode) -> Podcast? {
        library.subscriptions.first { $0.feedURL == e.podcastFeed } ?? catalog.all.first { $0.feedURL == e.podcastFeed }
    }

    private func openProfile(_ e: Episode) {
        if let p = podcast(for: e) { onOpenPodcast(p) }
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
        // Andra stilar än Athena gäller på iPhone och iPad stående; iPad liggande har alltid sin egen layout
        let style = playerStyle

        GeometryReader { geo in
            let artSize = min(geo.size.width - 40, geo.size.height * (geo.size.height < 700 ? 0.34 : 0.42), 400)

            // iPad liggande: omslaget till vänster och allt annat till höger
            let wide = geo.size.width > geo.size.height && geo.size.width >= 900
            let wideArt = min(geo.size.height * 0.62, geo.size.width * 0.4, 520)
            VStack(spacing: 0) {
                if wide || style == "athena" {
                // Översta raden: stäng, var det spelas från, Chromecast
                HStack {
                    Button { close() } label: {
                        Image(systemName: onClose == nil ? "chevron.down" : "sidebar.trailing")
                            .font(.title2.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Stäng spelaren")
                    Spacer()
                    VStack(spacing: 2) {
                        if let device = cast.deviceName {
                            Label(device, systemImage: "tv.and.mediabox")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                        } else {
                            Text("SPELAS FRÅN")
                                .font(.caption2.weight(.bold))
                                .tracking(1.5)
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        Text(e.podcastTitle)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { openProfile(e) }
                    Spacer()
                    // Dela avsnittet från där man är just nu
                    ShareLink(item: ShareLinks.url(for: e, at: clock.time),
                              message: Text(ShareLinks.message(for: e, at: clock.time))) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.title3.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Dela från här")
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                }

                if wide {
                    HStack(spacing: 56) {
                        Artwork(url: e.artworkURL, size: wideArt, radius: 12)
                            .shadow(color: .black.opacity(0.45), radius: 28, x: 0, y: 16)
                            .scaleEffect(player.isPlaying ? 1 : 0.9)
                            .animation(.spring(response: 0.45, dampingFraction: 0.72), value: player.isPlaying)
                        VStack(spacing: 0) {
                            Spacer(minLength: 8)
                        VStack(alignment: .leading, spacing: 0) {
                            // Titel och podd till vänster, spara och meny till höger
                            HStack(alignment: .center, spacing: 6) {
                                VStack(alignment: .leading, spacing: 2) {
                                    MarqueeText(text: e.title, font: .title2.weight(.bold), alignment: .leading)
                                    Text(e.podcastTitle)
                                        .font(.title3)
                                        .foregroundStyle(.white.opacity(0.6))
                                        .lineLimit(1)
                                        .contentShape(Rectangle())
                                        .onTapGesture { openProfile(e) }
                                        .accessibilityAddTraits(.isButton)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Button {
                                    library.toggleSaved(e)
                                } label: {
                                    Image(systemName: library.isSaved(e) ? "heart.fill" : "heart")
                                        .contentTransition(.symbolEffect(.replace))
                                        .symbolEffect(.bounce, value: library.isSaved(e))
                                        .font(.title2)
                                        .foregroundStyle(library.isSaved(e) ? Theme.accent : Color.white.opacity(0.85))
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(PressableStyle())
                                .sensoryFeedback(.success, trigger: library.isSaved(e))
                                .accessibilityLabel(library.isSaved(e) ? "Ta bort från sparade" : "Spara avsnitt")
                                EpisodeMenu(episode: e, color: .white.opacity(0.85))
                                    .frame(width: 44, height: 44)
                            }

                            // Kapitel för ljudböcker
                            HStack(spacing: 8) {
                                let ch = chapters(for: e)
                                if let i = ch.firstIndex(where: { $0.id == e.id }) {
                                    Button { showChapters = true } label: {
                                        Chip(icon: "list.number", text: I18n.t("Kapitel \(i + 1) av \(ch.count)"))
                                    }
                                }
                                // Kapitel inne i avsnittet: visar det som spelas nu, tryck för hela listan
                                if let i = Chapters.current(player.chapters, at: shownTime), ch.isEmpty {
                                    Button { showEpChapters = true } label: {
                                        Chip(icon: "list.bullet.indent", text: player.chapters[i].title)
                                    }
                                }
                            }
                            .buttonStyle(PressableStyle())
                            .padding(.top, 8)

                            // Rak tidslinje
                            VStack(spacing: 2) {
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
                                .foregroundStyle(.white.opacity(0.6))
                            }
                            .padding(.top, 14)

                            // Bakåt, spela, framåt – utan ringar
                            HStack {
                                Spacer()
                                Button { player.skip(-Double(skipBack)); backTaps += 1 } label: {
                                    Image(systemName: "gobackward.\(skipBack)").font(.system(size: 34, weight: .semibold))
                                        .symbolEffect(.bounce, value: backTaps)
                                        .frame(width: 70, height: 70)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Bakåt \(skipBack) sekunder")
                                Spacer()
                                Button { player.toggle() } label: {
                                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                        .contentTransition(.symbolEffect(.replace))
                                        .symbolEffect(.bounce, value: player.isPlaying)
                                        .font(.system(size: 52, weight: .bold))
                                        .frame(width: 80, height: 80)
                                        .contentShape(Rectangle())
                                }
                                .sensoryFeedback(.impact(weight: .medium), trigger: player.isPlaying)
                                .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
                                Spacer()
                                Button { player.skip(Double(skipForward)); fwdTaps += 1 } label: {
                                    Image(systemName: "goforward.\(skipForward)").font(.system(size: 34, weight: .semibold))
                                        .symbolEffect(.bounce, value: fwdTaps)
                                        .frame(width: 70, height: 70)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Framåt \(skipForward) sekunder")
                                Spacer()
                            }
                            .buttonStyle(PressableStyle())
                            .padding(.top, 10)

                        }
                        .padding(.horizontal, 28)

                        // Nästa avsnitt i kön eller nästa kapitel
                        if let next = nextUp(e) {
                            Button {
                                if library.queue.first?.id == next.episode.id { onOpenQueue() } else { player.play(next.episode) }
                            } label: {
                                HStack(spacing: 10) {
                                    Artwork(url: next.episode.artworkURL, size: 30, radius: 6)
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
                                .padding(.vertical, 6)
                                .glassButton(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(PressableStyle())
                            .padding(.horizontal, 24)
                            .padding(.top, 8)
                        }

                        // Nedersta raden: bara ikoner
                        HStack {
                            Button { showSpeed = true } label: {
                                Text(rateText(Double(player.rate)))
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(abs(player.rate - 1) > 0.01 ? Theme.accent : Color.white.opacity(0.85))
                                    .frame(width: 56, height: 44)
                            }
                            .accessibilityLabel("Hastighet")
                            Spacer()
                            Button { showSleep = true } label: {
                                Group {
                                    if player.sleepAtEpisodeEnd {
                                        Image(systemName: "moon.zzz.fill").font(.title2)
                                    } else if let end = player.sleepEnd {
                                        TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                            Text(max(0, end.timeIntervalSince(ctx.date)).clock)
                                                .font(.subheadline.weight(.bold).monospacedDigit())
                                        }
                                    } else {
                                        Image(systemName: "moon.zzz").font(.title2)
                                    }
                                }
                                .foregroundStyle(sleepActive ? Theme.accent : Color.white.opacity(0.85))
                                .frame(width: 56, height: 44)
                            }
                            .accessibilityLabel("Sovtimer")
                            Spacer()
                            OutputButton()
                                .frame(width: 56, height: 44)
                                .accessibilityLabel("Spela på")
                            Spacer()
                            Button { onOpenQueue() } label: {
                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: "list.bullet").font(.title2.weight(.medium))
                                    if !library.queue.isEmpty {
                                        Text("\(library.queue.count)")
                                            .font(.caption2.weight(.heavy))
                                            .foregroundStyle(Theme.onAccent)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Theme.accent, in: Capsule())
                                            .offset(x: 12, y: -8)
                                    }
                                }
                                .foregroundStyle(Color.white.opacity(0.85))
                                .frame(width: 56, height: 44)
                            }
                            .accessibilityLabel("Kö")
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.horizontal, 34)
                        .padding(.top, 6)
                        .padding(.bottom, 6)
                            Spacer(minLength: 8)
                        }
                        .frame(maxWidth: 560)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 40)
                } else if style == "apple" {
                    appleLayout(e, geo: geo, total: total, shownTime: shownTime)
                } else if style == "spotify" {
                    spotifyLayout(e, geo: geo, total: total, shownTime: shownTime)
                } else if style == "cover" {
                    coverLayout(e, geo: geo, total: total, shownTime: shownTime)
                } else {
                    // Stort omslag
                    Spacer(minLength: 8)
                    Artwork(url: e.artworkURL, size: artSize, radius: 12)
                        .shadow(color: .black.opacity(0.45), radius: 28, x: 0, y: 16)
                        .scaleEffect(player.isPlaying ? 1 : 0.9)
                        .animation(.spring(response: 0.45, dampingFraction: 0.72), value: player.isPlaying)
                    Spacer(minLength: 8)

    VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        // Titel och podd till vänster, spara och meny till höger
                        HStack(alignment: .center, spacing: 6) {
                            VStack(alignment: .leading, spacing: 2) {
                                MarqueeText(text: e.title, font: .title2.weight(.bold), alignment: .leading)
                                Text(e.podcastTitle)
                                    .font(.title3)
                                    .foregroundStyle(.white.opacity(0.6))
                                    .lineLimit(1)
                                    .contentShape(Rectangle())
                                    .onTapGesture { openProfile(e) }
                                    .accessibilityAddTraits(.isButton)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                library.toggleSaved(e)
                            } label: {
                                Image(systemName: library.isSaved(e) ? "heart.fill" : "heart")
                                    .contentTransition(.symbolEffect(.replace))
                                    .symbolEffect(.bounce, value: library.isSaved(e))
                                    .font(.title2)
                                    .foregroundStyle(library.isSaved(e) ? Theme.accent : Color.white.opacity(0.85))
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(PressableStyle())
                            .sensoryFeedback(.success, trigger: library.isSaved(e))
                            .accessibilityLabel(library.isSaved(e) ? "Ta bort från sparade" : "Spara avsnitt")
                            EpisodeMenu(episode: e, color: .white.opacity(0.85))
                                .frame(width: 44, height: 44)
                        }

                        // Kapitel för ljudböcker
                        HStack(spacing: 8) {
                            let ch = chapters(for: e)
                            if let i = ch.firstIndex(where: { $0.id == e.id }) {
                                Button { showChapters = true } label: {
                                    Chip(icon: "list.number", text: I18n.t("Kapitel \(i + 1) av \(ch.count)"))
                                }
                            }
                            // Kapitel inne i avsnittet: visar det som spelas nu, tryck för hela listan
                            if let i = Chapters.current(player.chapters, at: shownTime), ch.isEmpty {
                                Button { showEpChapters = true } label: {
                                    Chip(icon: "list.bullet.indent", text: player.chapters[i].title)
                                }
                            }
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.top, 8)

                        // Rak tidslinje
                        VStack(spacing: 2) {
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
                            .foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(.top, 14)

                        // Bakåt, spela, framåt – utan ringar
                        HStack {
                            Spacer()
                            Button { player.skip(-Double(skipBack)); backTaps += 1 } label: {
                                Image(systemName: "gobackward.\(skipBack)").font(.system(size: 34, weight: .semibold))
                                    .symbolEffect(.bounce, value: backTaps)
                                    .frame(width: 70, height: 70)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Bakåt \(skipBack) sekunder")
                            Spacer()
                            Button { player.toggle() } label: {
                                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                    .contentTransition(.symbolEffect(.replace))
                                    .symbolEffect(.bounce, value: player.isPlaying)
                                    .font(.system(size: 52, weight: .bold))
                                    .frame(width: 80, height: 80)
                                    .contentShape(Rectangle())
                            }
                            .sensoryFeedback(.impact(weight: .medium), trigger: player.isPlaying)
                            .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
                            Spacer()
                            Button { player.skip(Double(skipForward)); fwdTaps += 1 } label: {
                                Image(systemName: "goforward.\(skipForward)").font(.system(size: 34, weight: .semibold))
                                    .symbolEffect(.bounce, value: fwdTaps)
                                    .frame(width: 70, height: 70)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Framåt \(skipForward) sekunder")
                            Spacer()
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.top, 10)

                    }
                    .padding(.horizontal, 28)

                    // Nästa avsnitt i kön eller nästa kapitel
                    if let next = nextUp(e) {
                        Button {
                            if library.queue.first?.id == next.episode.id { onOpenQueue() } else { player.play(next.episode) }
                        } label: {
                            HStack(spacing: 10) {
                                Artwork(url: next.episode.artworkURL, size: 30, radius: 6)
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
                            .padding(.vertical, 6)
                            .glassButton(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                    }

                    // Nedersta raden: bara ikoner
                    HStack {
                        Button { showSpeed = true } label: {
                            Text(rateText(Double(player.rate)))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(abs(player.rate - 1) > 0.01 ? Theme.accent : Color.white.opacity(0.85))
                                .frame(width: 56, height: 44)
                        }
                        .accessibilityLabel("Hastighet")
                        Spacer()
                        Button { showSleep = true } label: {
                            Group {
                                if player.sleepAtEpisodeEnd {
                                    Image(systemName: "moon.zzz.fill").font(.title2)
                                } else if let end = player.sleepEnd {
                                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                        Text(max(0, end.timeIntervalSince(ctx.date)).clock)
                                            .font(.subheadline.weight(.bold).monospacedDigit())
                                    }
                                } else {
                                    Image(systemName: "moon.zzz").font(.title2)
                                }
                            }
                            .foregroundStyle(sleepActive ? Theme.accent : Color.white.opacity(0.85))
                            .frame(width: 56, height: 44)
                        }
                        .accessibilityLabel("Sovtimer")
                        Spacer()
                        OutputButton()
                            .frame(width: 56, height: 44)
                            .accessibilityLabel("Spela på")
                        Spacer()
                        Button { onOpenQueue() } label: {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: "list.bullet").font(.title2.weight(.medium))
                                if !library.queue.isEmpty {
                                    Text("\(library.queue.count)")
                                        .font(.caption2.weight(.heavy))
                                        .foregroundStyle(Theme.onAccent)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Theme.accent, in: Capsule())
                                        .offset(x: 12, y: -8)
                                }
                            }
                            .foregroundStyle(Color.white.opacity(0.85))
                            .frame(width: 56, height: 44)
                        }
                        .accessibilityLabel("Kö")
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.horizontal, 34)
                    .padding(.top, 6)
                    .padding(.bottom, 6)
                    }
                    // iPad stående: kontrollerna blir inte för breda
                    .frame(maxWidth: 600)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(.white)
        .background {
            ZStack {
                Theme.bg
                let pal = player.artPalette.isEmpty ? [player.artTint ?? Theme.card2] : player.artPalette
                switch playerStyle {
                case "spotify":
                    // Spotify: omslagets två starkaste färger uppifrån som tonar ner mot mörkt, ingen suddig bild
                    LinearGradient(stops: [.init(color: pal[0], location: 0),
                                           .init(color: pal[min(1, pal.count - 1)].opacity(0.75), location: 0.3),
                                           .init(color: (player.artTint ?? Theme.card2).opacity(0.35), location: 0.6),
                                           .init(color: Theme.bg, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                    RadialGradient(colors: [pal[min(2, pal.count - 1)].opacity(0.45), .clear], center: .topTrailing, startRadius: 0, endRadius: 360)
                case "cover":
                    // Omslag: den skarpa bilden fyller överdelen (ända upp under klockan) och tonar ut
                    // i omslagets färger, som flyter sakta under bilden
                    ArtFlow(colors: pal, animate: player.isPlaying)
                    BlurredArtwork(url: e.artworkURL, blur: 50, brightness: -0.22)
                        .opacity(0.55)
                    GeometryReader { g in
                        let h = min(g.size.width * 1.1, g.size.height * 0.64)
                        RemoteImage(url: e.artworkURL, maxPixel: 1400) { Color.clear }
                            .frame(width: g.size.width, height: h)
                            .clipped()
                            .scaleEffect(player.isPlaying ? 1.04 : 1, anchor: .top)
                            .animation(.easeInOut(duration: 6), value: player.isPlaying)
                            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.4),
                                                         .init(color: .black.opacity(0.6), location: 0.62), .init(color: .black.opacity(0.2), location: 0.82),
                                                         .init(color: .clear, location: 1)],
                                                 startPoint: .top, endPoint: .bottom))
                    }
                    LinearGradient(colors: [.clear, .black.opacity(0.5)], startPoint: .center, endPoint: .bottom)
                case "apple":
                    // Apple Music: omslagets färger som flyter runt sakta, med det suddiga omslaget över
                    ArtFlow(colors: pal, animate: player.isPlaying)
                    BlurredArtwork(url: e.artworkURL, blur: 70, brightness: -0.12)
                        .opacity(0.45)
                        .blendMode(.overlay)
                    LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)
                default:
                    // Athena: suddigt omslag med omslagets färger i mjuka fläckar, mörkare nedåt så knapparna syns
                    BlurredArtwork(url: e.artworkURL, blur: 80, brightness: -0.2)
                        .opacity(0.7)
                    ArtFlow(colors: pal, animate: player.isPlaying)
                        .opacity(0.75)
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                                           .init(color: Theme.bg.opacity(0.35), location: 0.45),
                                           .init(color: Theme.bg.opacity(0.9), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
            .animation(.easeInOut(duration: 0.8), value: player.artPalette)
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
        .glassButton(Color.white.opacity(0.12), in: Capsule())
    }
}

/// En rad text som sakta rullar i sidled om den inte får plats
struct MarqueeText: View {
    let text: String
    var font: Font = .title3.weight(.heavy)
    var alignment: Alignment = .center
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
                    .frame(width: g.size.width, alignment: over ? .leading : alignment)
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
            Tx("Hastighet och ljud").font(.headline)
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
                            .glassButton(on ? Theme.accent : Color.white.opacity(0.1), tint: on ? Theme.accent : Optional<Color>.none, in: Capsule())
                    }
                }
            }
            .buttonStyle(PressableStyle())

            // Ljudet: hoppa över tystnad och röstförstärkning
            VStack(spacing: 0) {
                Toggle(isOn: $player.skipSilence) {
                    VStack(alignment: .leading, spacing: 2) {
                        Tx("Hoppa över tystnad").font(.body.weight(.semibold))
                        Group {
                            if player.silenceSaved >= 60 {
                                Text(I18n.t("Har sparat # min").replacingOccurrences(of: "#", with: "\(Int(player.silenceSaved / 60))"))
                            } else {
                                Tx("Pauser spelas snabbare")
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                    }
                }
                .padding(.vertical, 12)
                Divider().overlay(Color.white.opacity(0.08))
                Toggle(isOn: $player.voiceBoost) {
                    VStack(alignment: .leading, spacing: 2) {
                        Tx("Röstförstärkning").font(.body.weight(.semibold))
                        Tx("Tydligare röster och jämnare ljud").font(.footnote).foregroundStyle(Theme.secondary)
                    }
                }
                .padding(.vertical, 12)
            }
            .tint(Theme.accent)
            .padding(.horizontal, 16)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                        .glassButton(Color.red.opacity(0.18), tint: Color.red.opacity(0.35), in: Capsule())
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
            .glassButton(on ? Theme.accent : Color.white.opacity(0.1), tint: on ? Theme.accent : Optional<Color>.none, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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


/// Egen tidslinje: dra eller tryck var som helst för att hoppa dit
private struct Scrubber: View {
    let value: Double
    let total: Double
    var onChanged: (Double) -> Void
    var onEnded: (Double) -> Void
    @State private var dragging = false
    @EnvironmentObject var player: Player
    /// Utseendet på tidslinjen (Inställningar → Utseende → Tidslinje)
    @AppStorage("scrubberStyle") private var style = "line"

    var body: some View {
        GeometryReader { g in
            let w = max(g.size.width, 1)
            let f = total > 0 ? min(1, max(0, value / total)) : 0
            let h: CGFloat = dragging ? 7 : 4
            let knob: CGFloat = dragging ? 18 : 12
            ScrubberTrack(style: ScrubberStyle(rawValue: style) ?? .line, fraction: f, dragging: dragging,
                          playing: player.isPlaying, barHeight: h, knob: knob)
            .frame(width: w)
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


/// Kapitlen i avsnittet som spelas: tryck för att hoppa dit
struct EpisodeChapterSheet: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let now = Chapters.current(player.chapters, at: clock.time)
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    ForEach(Array(player.chapters.enumerated()), id: \.offset) { i, ch in
                        Button {
                            player.seek(to: ch.start)
                            if !player.isPlaying { player.toggle() }
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Group {
                                    if i == now { PlayingBars(animating: player.isPlaying) } else {
                                        Text("\(i + 1)").font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Theme.secondary)
                                    }
                                }
                                .frame(width: 24)
                                Text(ch.title)
                                    .font(.body.weight(i == now ? .semibold : .regular))
                                    .foregroundStyle(i == now ? Theme.accent : .white)
                                    .lineLimit(2)
                                Spacer(minLength: 8)
                                Text(ch.start.clock).font(.footnote.monospacedDigit()).foregroundStyle(Theme.secondary)
                            }
                        }
                        .id(i)
                        .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .onAppear { if let now { proxy.scrollTo(now, anchor: .center) } }
            }
            .navigationTitle(I18n.t("Kapitel"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button { dismiss() } label: { Tx("Klar") } }
            }
        }
        .presentationBackground(Theme.card)
        .preferredColorScheme(.dark)
    }
}


/// Hur tidslinjen i spelaren ser ut
enum ScrubberStyle: String, CaseIterable {
    case line, wave, thick, dots

    var title: String {
        switch self {
        case .line: return "Klassisk"
        case .wave: return "Våg"
        case .thick: return "Tjock"
        case .dots: return "Prickar"
        }
    }
}

/// Själva tidslinjen: den spelade delen och resten, i vald stil. Vågen gungar medan det spelas.
struct ScrubberTrack: View {
    let style: ScrubberStyle
    let fraction: Double
    var dragging = false
    var playing = false
    var barHeight: CGFloat = 4
    var knob: CGFloat = 12
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: style != .wave || !playing || reduceMotion)) { ctx in
            Canvas { g, size in
                let w = size.width, mid = size.height / 2
                let x = w * fraction
                let t = ctx.date.timeIntervalSinceReferenceDate
                switch style {
                case .line:
                    bar(g, from: 0, to: w, mid: mid, h: barHeight, color: .white.opacity(0.25))
                    bar(g, from: 0, to: max(barHeight, x), mid: mid, h: barHeight, color: .white)
                    dot(g, x: x, w: w, mid: mid, d: knob)
                case .thick:
                    let h = barHeight * 2.4
                    bar(g, from: 0, to: w, mid: mid, h: h, color: .white.opacity(0.2))
                    bar(g, from: 0, to: max(h, x), mid: mid, h: h, color: Theme.accent)
                    if dragging { dot(g, x: x, w: w, mid: mid, d: knob) }
                case .wave:
                    // Den spelade delen är en våg som rör sig; resten är en rak linje
                    let amp: CGFloat = dragging ? 0 : 3.5
                    let len: CGFloat = 26
                    let phase = (playing && !reduceMotion) ? t * 6 : 0
                    var p = Path()
                    var px: CGFloat = 0
                    p.move(to: CGPoint(x: 0, y: mid + amp * sin(phase)))
                    while px < x {
                        px = min(x, px + 1.5)
                        p.addLine(to: CGPoint(x: px, y: mid + amp * sin(Double(px / len) * .pi * 2 + phase)))
                    }
                    var rest = Path()
                    rest.move(to: CGPoint(x: min(w, x + 4), y: mid))
                    rest.addLine(to: CGPoint(x: w, y: mid))
                    g.stroke(rest, with: .color(.white.opacity(0.25)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    g.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                    // En lodrät markör, som i Android
                    let m = CGRect(x: min(max(0, x - 2.5), w - 5), y: mid - (dragging ? 11 : 8), width: 5, height: dragging ? 22 : 16)
                    g.fill(Path(roundedRect: m, cornerRadius: 2.5), with: .color(.white))
                case .dots:
                    let n = max(8, Int(w / 9))
                    let step = w / CGFloat(n)
                    for i in 0..<n {
                        let cx = step * (CGFloat(i) + 0.5)
                        let on = cx <= x
                        let d: CGFloat = on ? 5 : 4
                        g.fill(Path(ellipseIn: CGRect(x: cx - d / 2, y: mid - d / 2, width: d, height: d)),
                               with: .color(on ? .white : .white.opacity(0.25)))
                    }
                    dot(g, x: x, w: w, mid: mid, d: knob)
                }
            }
        }
    }

    private func bar(_ g: GraphicsContext, from a: CGFloat, to b: CGFloat, mid: CGFloat, h: CGFloat, color: Color) {
        g.fill(Path(roundedRect: CGRect(x: a, y: mid - h / 2, width: max(0, b - a), height: h), cornerRadius: h / 2), with: .color(color))
    }

    private func dot(_ g: GraphicsContext, x: CGFloat, w: CGFloat, mid: CGFloat, d: CGFloat) {
        let cx = min(max(d / 2, x), w - d / 2)
        var c = g
        c.addFilter(.shadow(color: .black.opacity(0.3), radius: 3))
        c.fill(Path(ellipseIn: CGRect(x: cx - d / 2, y: mid - d / 2, width: d, height: d)), with: .color(.white))
    }
}


// MARK: - Spelarstilarna Apple Music och Spotify

extension NowPlayingView {
    /// Apple Music: grepplist överst, stort omslag som krymper vid paus, rena knappar utan ringar
    @ViewBuilder
    func appleLayout(_ e: Episode, geo: GeometryProxy, total: Double, shownTime: Double) -> some View {
        let art = min(geo.size.width - 56, geo.size.height * (geo.size.height < 700 ? 0.36 : 0.44), 420)
        VStack(spacing: 0) {
            Capsule().fill(.white.opacity(0.4))
                .frame(width: 38, height: 5)
                .padding(.top, 10)
                .frame(maxWidth: .infinity, minHeight: 30)
                .contentShape(Rectangle())
                .onTapGesture { close() }
                .accessibilityLabel("Stäng spelaren")
                .accessibilityAddTraits(.isButton)
            Spacer(minLength: 10)
            Artwork(url: e.artworkURL, size: art, radius: 14)
                .shadow(color: .black.opacity(player.isPlaying ? 0.45 : 0.2), radius: player.isPlaying ? 30 : 12, x: 0, y: player.isPlaying ? 18 : 6)
                .scaleEffect(player.isPlaying ? 1 : 0.78)
                .animation(.spring(response: 0.5, dampingFraction: 0.7), value: player.isPlaying)
            Spacer(minLength: 10)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        MarqueeText(text: e.title, font: .title3.weight(.semibold), alignment: .leading)
                        Text(e.podcastTitle)
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.6))
                            .lineLimit(1)
                            .onTapGesture { openProfile(e) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    saveButton(e, size: 32, circle: true)
                    EpisodeMenu(episode: e, color: .white)
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.15), in: Circle())
                }
                episodeChips(e, shownTime: shownTime).padding(.top, 8)
                timeline(total: total, shownTime: shownTime).padding(.top, 14)
                HStack {
                    Spacer()
                    skipButton(back: true, size: 30)
                    Spacer()
                    playButton(size: 46, filledCircle: false)
                    Spacer()
                    skipButton(back: false, size: 30)
                    Spacer()
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 8)
            }
            .padding(.horizontal, 28)
            toolsRow(e)
                .padding(.horizontal, 34)
                .padding(.top, 8)
                .padding(.bottom, 10)
        }
        .frame(maxWidth: 600)
    }

    /// Spotify: rad överst med "Spelas från", stort omslag, stor vit spelknapp i en cirkel
    /// Spotify: spelaren fyller skärmen, och scrollar man nedåt kommer kort om avsnittet, kapitlen, kön och podden
    func spotifyLayout(_ e: Episode, geo: GeometryProxy, total: Double, shownTime: Double) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                spotifyMain(e, geo: geo, total: total, shownTime: shownTime)
                    .frame(height: geo.size.height)
                spotifyCards(e)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 40)
            }
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    func spotifyMain(_ e: Episode, geo: GeometryProxy, total: Double, shownTime: Double) -> some View {
        let art = min(geo.size.width - 48, geo.size.height * (geo.size.height < 700 ? 0.38 : 0.46), 440)
        VStack(spacing: 0) {
            HStack {
                Button { close() } label: {
                    Image(systemName: "chevron.down").font(.title3.weight(.semibold)).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Stäng spelaren")
                Spacer()
                VStack(spacing: 1) {
                    Text("SPELAS FRÅN PODD")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.75))
                    Text(e.podcastTitle).font(.subheadline.weight(.bold)).lineLimit(1)
                }
                .onTapGesture { openProfile(e) }
                Spacer()
                EpisodeMenu(episode: e, color: .white).frame(width: 44, height: 44)
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            Spacer(minLength: 14)
            Artwork(url: e.artworkURL, size: art, radius: 8)
                .shadow(color: .black.opacity(0.35), radius: 20, x: 0, y: 10)
            Spacer(minLength: 14)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        MarqueeText(text: e.title, font: .title2.weight(.bold), alignment: .leading)
                        Text(e.podcastTitle)
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                            .onTapGesture { openProfile(e) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button { library.toggleSaved(e) } label: {
                        Image(systemName: library.isSaved(e) ? "checkmark.circle.fill" : "plus.circle")
                            .contentTransition(.symbolEffect(.replace))
                            .symbolEffect(.bounce, value: library.isSaved(e))
                            .font(.system(size: 26))
                            .foregroundStyle(library.isSaved(e) ? Theme.accent : .white)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressableStyle())
                    .sensoryFeedback(.success, trigger: library.isSaved(e))
                    .accessibilityLabel(library.isSaved(e) ? "Ta bort från sparade" : "Spara avsnitt")
                }
                episodeChips(e, shownTime: shownTime).padding(.top, 6)
                timeline(total: total, shownTime: shownTime, remaining: false).padding(.top, 10)
                HStack {
                    Button { showSpeed = true } label: {
                        Text(rateText(Double(player.rate)))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(abs(player.rate - 1) > 0.01 ? Theme.accent : .white)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Hastighet")
                    Spacer()
                    skipButton(back: true, size: 28)
                    Spacer()
                    playButton(size: 30, filledCircle: true)
                    Spacer()
                    skipButton(back: false, size: 28)
                    Spacer()
                    sleepButton(size: 22)
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 4)
                HStack {
                    OutputButton().frame(width: 44, height: 44).accessibilityLabel("Spela på")
                    Spacer()
                    ShareLink(item: ShareLinks.url(for: e, at: clock.time),
                              message: Text(ShareLinks.message(for: e, at: clock.time))) {
                        Image(systemName: "square.and.arrow.up").font(.title3).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Dela från här")
                    queueButton(size: 20)
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.top, 6)
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
            // En liten vink om att det finns mer längre ner
            Image(systemName: "chevron.compact.down")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(.white.opacity(0.35))
                .padding(.bottom, 4)
        }
    }

    /// Omslag: bilden fyller hela övre delen (ända upp under klockan) och tonar ut i en suddig version av sig själv
    @ViewBuilder
    func coverLayout(_ e: Episode, geo: GeometryProxy, total: Double, shownTime: Double) -> some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                HStack {
                    Button { close() } label: {
                        Image(systemName: "chevron.down").font(.title3.weight(.bold))
                            .frame(width: 40, height: 40)
                            .background(.black.opacity(0.4), in: Circle())
                    }
                    .accessibilityLabel("Stäng spelaren")
                    Spacer()
                    EpisodeMenu(episode: e, color: .white)
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.4), in: Circle())
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            MarqueeText(text: e.title, font: .title.weight(.bold), alignment: .leading)
                            Text(e.podcastTitle)
                                .font(.title3.weight(.medium))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(1)
                                .onTapGesture { openProfile(e) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        saveButton(e, size: 36, circle: true)
                    }
                    .shadow(color: .black.opacity(0.35), radius: 8)
                    episodeChips(e, shownTime: shownTime).padding(.top, 8)
                    timeline(total: total, shownTime: shownTime).padding(.top, 12)
                    HStack {
                        Spacer()
                        skipButton(back: true, size: 30)
                        Spacer()
                        playButton(size: 30, filledCircle: true)
                        Spacer()
                        skipButton(back: false, size: 30)
                        Spacer()
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.top, 6)
                }
                .padding(.horizontal, 24)
                toolsRow(e)
                    .padding(.horizontal, 34)
                    .padding(.top, 6)
                    .padding(.bottom, 10)
            }
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
    }

    /// Ett kort i Spotify-stilen, tonat i omslagets färg
    func spotifyCard<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    Theme.card
                    (player.artTint ?? Theme.card2).opacity(0.35)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
    }

    @ViewBuilder
    func spotifyCards(_ e: Episode) -> some View {
        // Om avsnittet
        if let summary = e.summary, !summary.isEmpty {
            spotifyCard {
                Text("Om avsnittet").font(.headline)
                Text(e.title).font(.subheadline.weight(.semibold))
                HStack(spacing: 6) {
                    if let d = e.pubDate { Text(d, format: .dateTime.day().month().year()) }
                    if player.duration > 0 { Text("·"); Text(player.duration.clock) }
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(aboutExpanded ? nil : 6)
                Button(LocalizedStringKey(aboutExpanded ? "Visa mindre" : "Visa mer")) {
                    withAnimation(.easeInOut(duration: 0.25)) { aboutExpanded.toggle() }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            }
        }
        // Kapitel i avsnittet
        if !player.chapters.isEmpty {
            spotifyCard {
                Text("Kapitel").font(.headline)
                let now = Chapters.current(player.chapters, at: clock.time)
                ForEach(Array(player.chapters.prefix(8).enumerated()), id: \.offset) { i, ch in
                    Button {
                        player.seek(to: ch.start)
                        if !player.isPlaying { player.toggle() }
                    } label: {
                        HStack(spacing: 12) {
                            Text(ch.start.clock)
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(i == now ? Theme.accent : .white.opacity(0.6))
                                .frame(width: 52, alignment: .leading)
                            Text(ch.title)
                                .font(.subheadline.weight(i == now ? .bold : .regular))
                                .foregroundStyle(i == now ? Theme.accent : .white)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                }
                if player.chapters.count > 8 {
                    Button("Alla kapitel") { showEpChapters = true }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                }
            }
        }
        // Härnäst i kön
        if !library.queue.isEmpty {
            spotifyCard {
                HStack {
                    Text("Härnäst i kön").font(.headline)
                    Spacer()
                    Button("Visa kön") { onOpenQueue() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                }
                ForEach(library.queue.prefix(3)) { q in
                    Button { player.play(q) } label: {
                        HStack(spacing: 12) {
                            Artwork(url: q.artworkURL, size: 46, radius: 6)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(q.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                                Text(q.podcastTitle).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
        // Om podden
        if let p = podcast(for: e) {
            spotifyCard {
                Text("Om podden").font(.headline)
                HStack(alignment: .top, spacing: 14) {
                    Artwork(url: p.artworkURL ?? e.artworkURL, size: 84, radius: 8)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.title).font(.title3.weight(.bold)).lineLimit(2)
                        if !p.author.isEmpty { Text(p.author).font(.subheadline).foregroundStyle(.white.opacity(0.7)).lineLimit(1) }
                    }
                }
                if let sum = p.summary, !sum.isEmpty {
                    Text(sum).font(.subheadline).foregroundStyle(.white.opacity(0.85)).lineLimit(4)
                }
                HStack(spacing: 10) {
                    let following = library.isSubscribed(p)
                    Button { library.toggleSubscription(p) } label: {
                        Text(following ? "Följer" : "Följ")
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .overlay(Capsule().strokeBorder(.white.opacity(following ? 0.9 : 0.5), lineWidth: 1))
                    }
                    .buttonStyle(PressableStyle())
                    .sensoryFeedback(.success, trigger: following)
                    Spacer()
                    Button { openProfile(e) } label: {
                        HStack(spacing: 4) {
                            Text("Visa podden")
                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(PressableStyle())
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: Delar som stilarna delar på

    func saveButton(_ e: Episode, size: CGFloat, circle: Bool) -> some View {
        Button { library.toggleSaved(e) } label: {
            Image(systemName: library.isSaved(e) ? "heart.fill" : "heart")
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: library.isSaved(e))
                .font(.system(size: size * 0.5, weight: .semibold))
                .foregroundStyle(library.isSaved(e) ? Theme.accent : .white)
                .frame(width: size, height: size)
                .background(circle ? Color.white.opacity(0.15) : .clear, in: Circle())
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.success, trigger: library.isSaved(e))
        .accessibilityLabel(library.isSaved(e) ? "Ta bort från sparade" : "Spara avsnitt")
    }

    @ViewBuilder
    func episodeChips(_ e: Episode, shownTime: Double) -> some View {
        let ch = chapters(for: e)
        let inner = Chapters.current(player.chapters, at: shownTime)
        if ch.firstIndex(where: { $0.id == e.id }) != nil || (inner != nil && ch.isEmpty) {
            HStack(spacing: 8) {
                if let i = ch.firstIndex(where: { $0.id == e.id }) {
                    Button { showChapters = true } label: {
                        Chip(icon: "list.number", text: I18n.t("Kapitel \(i + 1) av \(ch.count)"))
                    }
                }
                if let i = inner, ch.isEmpty {
                    Button { showEpChapters = true } label: {
                        Chip(icon: "list.bullet.indent", text: player.chapters[i].title)
                    }
                }
            }
            .buttonStyle(PressableStyle())
        }
    }

    func timeline(total: Double, shownTime: Double, remaining: Bool = true) -> some View {
        VStack(spacing: 2) {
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
                Text(remaining ? "-" + max(0, player.duration - shownTime).clock : player.duration.clock)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.white.opacity(0.6))
        }
    }

    func skipButton(back: Bool, size: CGFloat) -> some View {
        let secs = back ? skipBack : skipForward
        return Button {
            player.skip(back ? -Double(secs) : Double(secs))
            if back { backTaps += 1 } else { fwdTaps += 1 }
        } label: {
            Image(systemName: (back ? "gobackward." : "goforward.") + "\(secs)")
                .font(.system(size: size, weight: .semibold))
                .symbolEffect(.bounce, value: back ? backTaps : fwdTaps)
                .frame(width: size * 2, height: size * 2)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(back ? "Bakåt \(secs) sekunder" : "Framåt \(secs) sekunder")
    }

    /// Spela/pausa: rent tecken (Apple Music) eller svart tecken i en vit cirkel (Spotify)
    func playButton(size: CGFloat, filledCircle: Bool) -> some View {
        Button { player.toggle() } label: {
            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: player.isPlaying)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(filledCircle ? Color.black : Color.white)
                .frame(width: filledCircle ? size * 2.3 : size * 1.7, height: filledCircle ? size * 2.3 : size * 1.7)
                .background(filledCircle ? Color.white : Color.clear, in: Circle())
                .contentShape(Circle())
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: player.isPlaying)
        .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
    }

    func sleepButton(size: CGFloat) -> some View {
        Button { showSleep = true } label: {
            Image(systemName: sleepActive ? "moon.zzz.fill" : "moon.zzz")
                .font(.system(size: size))
                .foregroundStyle(sleepActive ? Theme.accent : .white)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Sovtimer")
    }

    func queueButton(size: CGFloat) -> some View {
        Button { onOpenQueue() } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "list.bullet").font(.system(size: size, weight: .medium))
                if !library.queue.isEmpty {
                    Text("\(library.queue.count)")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Theme.accent, in: Capsule())
                        .offset(x: 12, y: -8)
                }
            }
            .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Kö")
    }

    /// Nedersta raden i Apple Music-stilen: hastighet, sovtimer, spela på, kö
    func toolsRow(_ e: Episode) -> some View {
        HStack {
            Button { showSpeed = true } label: {
                Text(rateText(Double(player.rate)))
                    .font(.headline)
                    .foregroundStyle(abs(player.rate - 1) > 0.01 ? Theme.accent : Color.white.opacity(0.8))
                    .frame(width: 56, height: 44)
            }
            .accessibilityLabel("Hastighet")
            Spacer()
            sleepButton(size: 20)
            Spacer()
            OutputButton().frame(width: 56, height: 44).accessibilityLabel("Spela på")
            Spacer()
            queueButton(size: 20)
        }
        .foregroundStyle(.white.opacity(0.8))
        .buttonStyle(PressableStyle())
    }
}

/// Omslagets färger som stora, mjuka fläckar som flyter runt sakta (som Apple Musics spelare)
struct ArtFlow: View {
    let colors: [Color]
    var animate: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion || !animate)) { ctx in
            Canvas { g, size in
                let t: Double = ctx.date.timeIntervalSinceReferenceDate
                let w = Double(size.width), h = Double(size.height)
                let base = colors.first ?? .gray
                g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base.opacity(0.9)))
                g.drawLayer { l in
                    l.addFilter(.blur(radius: 70))
                    for i in 0..<5 {
                        let c = colors[i % max(1, colors.count)]
                        let fi = Double(i)
                        let cx: Double = w * (0.5 + 0.38 * sin(t * (0.07 + fi * 0.013) + fi * 1.9))
                        let cy: Double = h * (0.35 + 0.3 * cos(t * (0.05 + fi * 0.011) + fi * 2.7))
                        let r: Double = w * (0.55 + 0.12 * sin(t * 0.09 + fi))
                        let rect = CGRect(x: cx - r, y: cy - r * 0.8, width: r * 2, height: r * 1.6)
                        l.fill(Path(ellipseIn: rect), with: .color(c.opacity(0.85)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

