import SwiftUI

enum AppTab: CaseIterable {
    case home, search, books, library

    var title: String {
        switch self {
        case .home: return I18n.t("Hem")
        case .search: return I18n.t("Podcast")
        case .books: return I18n.t("Ljudböcker")
        case .library: return I18n.t("Bibliotek")
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "mic.fill"
        case .books: return "book.fill"
        case .library: return "books.vertical.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @EnvironmentObject var catalog: CatalogService
    @State private var tab: AppTab = .home
    @State private var showPlayer = false
    /// Profilen som öppnas när man trycker på poddens namn i spelaren
    @State private var openedPodcast: Podcast?
    @State private var showAdminShot = false
    @State private var shotPodcast: Podcast?
    @State private var shotShowAll = false
    @State private var shotChart = false
    /// Skärmbilder av en väljare under Utseende (pick_theme, pick_accent, pick_icon, pick_dock) eller statistiken (pick_stats)
    @State private var shotPicker: String?
    @Namespace private var playerNS
    @State private var libSegment: LibrarySegment = .pods
    @Environment(\.scenePhase) private var scenePhase
    @State private var lastRefresh = Date()
    @AppStorage("onboarded") private var onboarded = false
    @State private var splashDone = Shot.isActive && Shot.screen != "splash"

    @Environment(\.horizontalSizeClass) private var sizeClass
    /// iPad: spelaren som panel till höger (som Spotify), i stället för helskärm
    @State private var showPanel = false
    @AppStorage("dockStyle") private var dockRaw = "ios26"
    private var dock: DockStyle { DockStyle(rawValue: dockRaw) ?? .ios26 }
    /// Egen meny längst ner (Spotify, Kompakt, Klassisk) i stället för systemets. Bara iPhone; iPad har sidomenyn.
    private var customDock: Bool { dock != .ios26 && UIDevice.current.userInterfaceIdiom != .pad }
    /// Hur mycket plats den egna menyn tar längst ner, så att listorna går att rulla fram ovanför den
    private var dockHeight: CGFloat {
        let playing = player.current != nil
        switch dock {
        case .ios26: return 0
        case .spotify: return playing ? 112 : 52
        case .compact: return 64
        case .classic: return playing ? 108 : 52
        }
    }
    private var usesPanel: Bool { sizeClass == .regular && UIDevice.current.userInterfaceIdiom == .pad }

    var body: some View {
        // iPad: appen behåller hela skärmen (så att flikar och knappar fungerar som vanligt) och får plats
        // till höger för spelarpanelen, som går ända ut till skärmens kanter
        tabs
            .safeAreaPadding(.trailing, usesPanel && showPanel && player.current != nil ? 400 : 0)
            .overlay(alignment: .trailing) {
                if usesPanel && showPanel && player.current != nil {
                    NowPlayingView(onOpenPodcast: { p in openedPodcast = p }, onOpenQueue: {
                        libSegment = .queue
                        tab = .library
                    }, onClose: {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { showPanel = false }
                    })
                    .environmentObject(player.clock)
                    .frame(width: 400)
                    .frame(maxHeight: .infinity)
                    // Bakgrunden (omslaget) går ända upp under klockan och ner till kanten; innehållet håller sig i säkra ytan
                    .background(Theme.bg.ignoresSafeArea())
                    // Den suddiga bakgrunden får inte rinna ut över resten av appen åt vänster
                    .mask { Rectangle().ignoresSafeArea() }
                    .overlay(alignment: .leading) { Rectangle().fill(Color.white.opacity(0.08)).frame(width: 0.5).ignoresSafeArea() }
                    .transition(.move(edge: .trailing))
                }
            }
        .background(Theme.bg.ignoresSafeArea())
        .onChange(of: player.current?.id) { old, new in
            // Panelen öppnas av sig själv när man börjar spela något på iPad
            if usesPanel && old == nil && new != nil {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { showPanel = true }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Notiser om nya avsnitt: kom ihåg vad som redan finns och be iOS väcka appen senare
            if phase == .background {
                NewEpisodes.rememberLatest(library)
                NewEpisodes.schedule()
                // Widgeten visar det man lyssnade på senast, även om man inte tryckt spela sedan appen startade
                if let e = player.current ?? library.history.first {
                    WidgetBridge.update(e, position: library.position(for: e), duration: e.duration ?? 0)
                }
            }
            // Poddkatalogen hämtas varje gång appen öppnas, så nya poddar från admin syns direkt för alla
            if phase == .active {
                Task { await catalog.load(syncing: library) }
            }
            // Nya avsnitt hämtas när appen öppnas igen efter en stund
            if phase == .active && Date().timeIntervalSince(lastRefresh) > 15 * 60 {
                lastRefresh = Date()
                Task {
                    await catalog.load(syncing: library)
                    await library.refreshAll()
                }
            }
        }
        .task {
            await catalog.load(syncing: library)
            await catalog.checkAdmin()
            await prepareScreenshot()
        }
        .task {
            // Medan appen är öppen: kolla efter nya poddar varannan minut
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 120_000_000_000)
                if scenePhase == .active { await catalog.load(syncing: library) }
            }
        }
        // Första gången: välkomstsidan ligger direkt ovanpå allt (ingen glidande ruta),
        // så hemsidan syns inte innan välkomstsidan kommer fram
        .overlay {
            if !onboarded {
                OnboardingView {
                    withAnimation(.easeOut(duration: 0.3)) { onboarded = true }
                    if library.subscriptions.isEmpty { tab = .search }
                }
                .environmentObject(catalog)
                .background(ScreenBackground())
                .transition(.opacity)
                .zIndex(9)
            }
        }
        .overlay {
            if !splashDone {
                SplashView { splashDone = true }
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        // Frågar en gång om lov att visa notiser om nya avsnitt (inte under skärmbildstesterna)
        .task(id: onboarded) {
            if onboarded && !Shot.isActive && NewEpisodes.enabled {
                await NewEpisodes.requestPermission()
                NewEpisodes.schedule()
            }
        }
        .fullScreenCover(isPresented: $shotShowAll) {
            // "Visa alla" för svenska poddar (bara i testerna)
            NavigationStack { CategoryView(name: "Poddar på svenska", lang: "sv").podcastDestinations() }
                .environmentObject(library).environmentObject(player).environmentObject(catalog)
                .preferredColorScheme(.dark)
        }
        // Länkar som öppnar appen: delade avsnitt (athena://play?…) och widgeten (athena://resume)
        .onOpenURL { url in Task { await openLink(url) } }
        .sheet(item: $openedPodcast) { p in
            NavigationStack { PodcastView(podcast: p).podcastDestinations() }
                .environmentObject(library).environmentObject(player).environmentObject(catalog)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: Binding(get: { shotPicker != nil }, set: { if !$0 { shotPicker = nil } })) {
            NavigationStack { ListeningStats() }
        }
        .fullScreenCover(isPresented: $shotChart) {
            // "Visa alla" för Topp 50 i Finland (bara i testerna)
            NavigationStack { CategoryView(name: TopCharts.title(for: "fi"), chart: "fi").podcastDestinations() }
                .environmentObject(library).environmentObject(player).environmentObject(catalog)
                .preferredColorScheme(.dark)
        }
        .fullScreenCover(item: $shotPodcast) { p in
            NavigationStack { PodcastView(podcast: p).podcastDestinations() }
                .environmentObject(library).environmentObject(player).environmentObject(catalog)
                .preferredColorScheme(.dark)
        }
        .alert(player.errorMessage ?? "", isPresented: Binding(
            get: { player.errorMessage != nil },
            set: { if !$0 { player.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
        .sheet(isPresented: $showAdminShot) {
            AdminView().environmentObject(catalog).environmentObject(library).preferredColorScheme(.dark)
        }
        .onReceive(NotificationCenter.default.publisher(for: Player.openPlayer)) { _ in openPlayer() }
        .fullScreenCover(isPresented: $showPlayer) {
            NowPlayingView(onOpenPodcast: { p in
                showPlayer = false
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    openedPodcast = p
                }
            }, onOpenQueue: {
                showPlayer = false
                libSegment = .queue
                tab = .library
            })
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(player.clock)
            .environmentObject(catalog)
            .scrollIndicators(.hidden)
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
        }
    }
}

extension RootView {
    func openLink(_ url: URL) async {
        if url.host == "resume" {
            if player.current != nil {
                if !player.isPlaying { player.toggle() }
                openPlayer()
            }
            return
        }
        guard let link = ShareLinks.parse(url) else { return }
        let known = library.subscriptions.first { $0.feedURL == link.feed } ?? catalog.all.first { $0.feedURL == link.feed }
        let pod = known ?? Podcast(feedURL: link.feed, title: "", author: "", artworkURL: nil, summary: nil, category: nil)
        var eps = library.episodesByFeed[link.feed] ?? []
        if !eps.contains(where: { $0.id == link.episode }) { eps = await library.refresh(pod)?.episodes ?? [] }
        guard let e = eps.first(where: { $0.id == link.episode }) else {
            if known != nil { openedPodcast = pod }
            return
        }
        player.play(e)
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.seek(to: link.time)
        openPlayer()
    }

    /// Öppnar spelaren: på iPad som panel till höger (trycker man igen stängs den), annars i helskärm
    func openPlayer(toggle: Bool = false) {
        if usesPanel {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { showPanel = toggle ? !showPanel : true }
        } else {
            showPlayer = true
        }
    }

    /// Ställer in appen för en skärmbild (bara när den startas med -shot)
    /// Spelaren i testerna: hämtar bara den podd eller bok som behövs, så det går snabbt
    func prepareShotPlayer(_ screen: String) async {
        Shot.log("prepareShotPlayer \(screen) podcasts=\(catalog.podcasts.count) books=\(catalog.audiobooks.count)")
        for _ in 0..<60 where catalog.podcasts.isEmpty || catalog.audiobooks.isEmpty {
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        let episode: Episode?
        if screen == "playerbook" {
            let books = catalog.audiobooks
            guard let b = books.first(where: { $0.feedURL.lowercased().contains("librivox") }) ?? books.first,
                  let r = await library.refresh(b) else { return }
            let chapters = Array(r.episodes.reversed())
            episode = chapters.count > 2 ? chapters[2] : chapters.first
        } else {
            // En podd med neutralt omslag, så bilderna passar i reklam
            let preferred = ["The Rest Is History", "Historiepodden", "Vetenskapsradion Historia"]
            let pods = catalog.podcasts.filter { !$0.isAudiobook }
            guard let p = preferred.lazy.compactMap({ name in pods.first { $0.title.localizedCaseInsensitiveContains(name) } }).first ?? pods.first,
                  let r = await library.refresh(p) else { return }
            episode = r.episodes.first
        }
        Shot.log("episode=\(episode?.title ?? "nil") usesPanel=\(usesPanel) sizeClass=\(String(describing: sizeClass))")
        guard let e = episode else { return }
        player.play(e)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.pause()
        openPlayer()
        Shot.log("openPlayer klar showPanel=\(showPanel) showPlayer=\(showPlayer) current=\(player.current?.title ?? "nil")")
    }

    func prepareScreenshot() async {
        Shot.log("prepareScreenshot screen=\(Shot.screen ?? "nil") onboardingPage=\(String(describing: Shot.onboardingPage)) onboarded=\(onboarded)")
        guard let screen = Shot.screen, Shot.onboardingPage == nil else { return }
        if screen.hasSuffix("empty") {
            // Visa appen som för en ny användare: följ ingenting
            for p in library.subscriptions { library.toggleSubscription(p) }
            if screen == "libraryempty" { tab = .library }
            return
        }
        if screen == "settingsen" {
            // Testar att byta språk medan appen är igång (som i Inställningar), utan omstart
            if I18n.lang != "en" {
                UserDefaults.standard.set("en", forKey: "lang")
                return   // appen byggs om på engelska och kommer hit igen
            }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            NotificationCenter.default.post(name: Shot.openSettings, object: nil)
            return
        }
        if screen == "topchart" {
            shotChart = true
            await TopCharts.shared.refresh()
            return
        }
        if screen == "discover" || screen == "discoverbooks" {
            // Upptäck: kategorierna som bildkort, i Podcast eller Ljudböcker
            let books = screen == "discoverbooks"
            tab = books ? .books : .search
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            NotificationCenter.default.post(name: Shot.openDiscover, object: books)
            return
        }
        if screen == "explore" {
            // Podcast-fliken med topplistorna: behöver inte följa några poddar
            tab = .search
            await TopCharts.shared.refresh()
            return
        }
        if ["player", "playerspeed", "playerbook", "playeroutput"].contains(screen) || screen.hasPrefix("player_") || screen.hasPrefix("playertheme_") {
            await prepareShotPlayer(screen.hasPrefix("player_") || screen.hasPrefix("playertheme_") ? "player" : screen)
            return
        }
        // Biblioteket direkt, så att bilden inte tas på hemskärmen medan flödena laddas
        if screen == "library" { tab = .library }
        for p in catalog.podcasts where !library.isSubscribed(p) {
            library.toggleSubscription(p)
        }
        await library.refreshAll()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        if screen == "pick_stats" {
            library.seedShotStats()
            shotPicker = "stats"
            return
        }
        if screen.hasPrefix("look_") {
            // Hemskärmen med ett avsnitt i minispelaren, i utseendet som valts
            if let e = library.latestEpisodes.first {
                player.play(e)
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                player.pause()
            }
            return
        }
        switch screen {
        case "explore", "explore2": tab = .search
        case "library": tab = .library
        case "books": tab = .books
        case "queue":
            for e in library.latestEpisodes.prefix(3) { library.enqueue(e) }
            libSegment = .queue
            tab = .library
        case "playing", "player", "playerspeed":
            if let e = library.latestEpisodes.first {
                player.play(e)
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                player.pause()
                if screen != "playing" { openPlayer() }
            }
        case "playerbook":
            // Kapitel 3 i en LibriVox-bok, för att visa kapitlen i spelaren
            let books = catalog.audiobooks
            if let b = books.first(where: { $0.feedURL.lowercased().contains("librivox") }) ?? books.first,
               let r = await library.refresh(b) {
                let chapters = Array(r.episodes.reversed())
                if chapters.count > 2 {
                    player.play(chapters[2])
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    player.pause()
                    openPlayer()
                }
            }
        case "settings":
            NotificationCenter.default.post(name: Shot.openSettings, object: nil)
        case "admin", "adminselect":
            showAdminShot = true
        case "podcast", "podcastsearch":
            Shot.log("podcast: subs=\(library.subscriptions.count)")
            shotPodcast = library.subscriptions.first(where: { !$0.isAudiobook }) ?? library.subscriptions.first
        case "showall":
            shotShowAll = true
        case "book", "bookscrolled":
            // En LibriVox-bok med många kapitel om den finns (visar kapitellistan)
            let books = catalog.audiobooks
            shotPodcast = books.first(where: { $0.feedURL.lowercased().contains("librivox") }) ?? books.first
        default: break
        }
    }

    /// Appens flikar. På iOS 26 och senare blir flikraden och miniaspelaren Liquid Glass automatiskt.
    @ViewBuilder
    var tabs: some View {
        let view = TabView(selection: $tab) {
            Tab(AppTab.home.title, systemImage: AppTab.home.icon, value: AppTab.home) {
                HomeView(selectTab: { tab = $0 })
                    .tabEntrance(active: tab == .home)
                    .customDockSpace(customDock, height: dockHeight)
            }
            Tab(AppTab.search.title, systemImage: AppTab.search.icon, value: AppTab.search) {
                SearchView()
                    .tabEntrance(active: tab == .search)
                    .customDockSpace(customDock, height: dockHeight)
            }
            Tab(AppTab.books.title, systemImage: AppTab.books.icon, value: AppTab.books) {
                SearchView(books: true)
                    .tabEntrance(active: tab == .books)
                    .customDockSpace(customDock, height: dockHeight)
            }
            Tab(AppTab.library.title, systemImage: AppTab.library.icon, value: AppTab.library) {
                LibraryView(segment: $libSegment)
                    .tabEntrance(active: tab == .library)
                    .customDockSpace(customDock, height: dockHeight)
            }
        }
        // iPad: flikarna blir en sidomeny till vänster (på iPhone är det som förut)
        .tabViewStyle(.sidebarAdaptable)
        .sensoryFeedback(.selection, trigger: tab)

        if customDock {
            view
                .overlay(alignment: .bottom) {
                    CustomDock(style: dock, tab: $tab, ns: playerNS, openPlayer: { openPlayer(toggle: true) })
                }
        } else {
        if #available(iOS 26.1, *) {
            view
                .tabBarMinimizeBehavior(.onScrollDown)
                .tabViewBottomAccessory(isEnabled: player.current != nil) {
                    AccessoryMiniPlayer()
                        .contentShape(Rectangle())
                        .matchedTransitionSource(id: "player", in: playerNS)
                        .onTapGesture { openPlayer(toggle: true) }
                }
        } else {
            view
                .overlay(alignment: .bottom) {
                    if player.current != nil {
                        MiniPlayer()
                            .matchedTransitionSource(id: "player", in: playerNS)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 56)
                            .onTapGesture { openPlayer(toggle: true) }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: player.current?.id)
        }
        }
    }
}

extension View {
    /// Med egen meny: dölj systemets flikrad och lämna plats längst ner för den egna menyn
    @ViewBuilder func customDockSpace(_ on: Bool, height: CGFloat) -> some View {
        if on {
            self.toolbar(.hidden, for: .tabBar).safeAreaPadding(.bottom, height)
        } else {
            self
        }
    }
}

/// De egna menystilarna längst ner: Spotify, Kompakt och Klassisk
struct CustomDock: View {
    let style: DockStyle
    @Binding var tab: AppTab
    let ns: Namespace.ID
    let openPlayer: () -> Void
    @EnvironmentObject var player: Player
    @AppStorage("skipForward") private var skipForward = 30

    var body: some View {
        Group {
            switch style {
            case .spotify: spotify
            case .compact: compact
            case .classic: classic
            case .ios26: EmptyView()
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: player.current?.id)
    }

    // Spotify: ingen platta eller kant, bara en mjuk toning mot svart; minispelaren är ett kort i omslagets färg
    private var spotify: some View {
        VStack(spacing: 6) {
            if let e = player.current {
                HStack(spacing: 10) {
                    Artwork(url: e.artworkURL, size: 40, radius: 5)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(e.podcastTitle).font(.caption).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    playButton(size: 40)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .frame(height: 56)
                .background {
                    ZStack {
                        (player.artTint ?? Theme.card2)
                        Color.black.opacity(0.35)
                    }
                }
                .overlay(alignment: .bottom) { MiniProgress().frame(height: 2).padding(.horizontal, 8) }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(Rectangle())
                .matchedTransitionSource(id: "player", in: ns)
                .onTapGesture(perform: openPlayer)
                .padding(.horizontal, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            tabRow(selected: .white, other: Color(white: 0.7))
        }
        .padding(.top, 44)
        .background {
            LinearGradient(stops: [.init(color: .clear, location: 0),
                                   .init(color: Theme.bg.opacity(0.8), location: 0.45),
                                   .init(color: Theme.bg, location: 0.8)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    // Kompakt: en liten svävande kapsel med flikarna och spelknappen inbyggd
    private var compact: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases, id: \.self) { t in
                Button { tab = t } label: {
                    Image(systemName: t.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(tab == t ? Theme.accent : Color.white.opacity(0.55))
                        .scaleEffect(tab == t ? 1.1 : 1)
                        .frame(width: 46, height: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(t.title)
            }
            if let e = player.current {
                Rectangle().fill(Color.white.opacity(0.15)).frame(width: 0.5, height: 26).padding(.horizontal, 4)
                Artwork(url: e.artworkURL, size: 34, radius: 17)
                    .matchedTransitionSource(id: "player", in: ns)
                    .onTapGesture(perform: openPlayer)
                    .padding(.trailing, 4)
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 42, height: 42)
                        .background(Theme.accent, in: Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: tab)
        .sensoryFeedback(.selection, trigger: tab)
        .padding(.horizontal, 6)
        .frame(height: 56)
        .background(Theme.card.opacity(0.55), in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .overlay { Capsule().strokeBorder(Theme.accent.opacity(0.18), lineWidth: 0.5) }
        .padding(.bottom, 4)
    }

    // Klassisk: hel rad för minispelaren och en hel flikrad med text under
    private var classic: some View {
        VStack(spacing: 0) {
            if let e = player.current {
                HStack(spacing: 10) {
                    Artwork(url: e.artworkURL, size: 40, radius: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(e.podcastTitle).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    playButton(size: 40)
                    Button { player.skip(Double(skipForward)) } label: {
                        Image(systemName: "goforward.\(skipForward)").font(.title3).frame(width: 40, height: 40).contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("Framåt \(skipForward) sekunder")
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 56)
                .background(Theme.card2)
                .overlay(alignment: .top) { MiniProgress().frame(height: 2) }
                .contentShape(Rectangle())
                .matchedTransitionSource(id: "player", in: ns)
                .onTapGesture(perform: openPlayer)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
            }
            tabRow(selected: Theme.accent, other: Color(white: 0.55))
        }
        .background(Theme.card.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5) }
    }

    private func playButton(size: CGFloat) -> some View {
        Button { player.toggle() } label: {
            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: player.isPlaying)
                .font(.title3)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
    }

    private func tabRow(selected: Color, other: Color) -> some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { t in
                Button { tab = t } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon).font(.system(size: 21, weight: .semibold))
                            .scaleEffect(tab == t ? 1.08 : 1)
                        Text(t.title).font(.system(size: 10, weight: .semibold)).lineLimit(1)
                    }
                    .foregroundStyle(tab == t ? selected : other)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
                    .padding(.bottom, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: tab)
        .sensoryFeedback(.selection, trigger: tab)
    }
}

/// Miniaspelaren i glasfältet ovanför flikarna (iOS 26+)
@available(iOS 26.1, *)
struct AccessoryMiniPlayer: View {
    @AppStorage("skipForward") private var skipForward = 30
    @EnvironmentObject var player: Player
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        if let e = player.current {
            HStack(spacing: 10) {
                Artwork(url: e.artworkURL, size: 32, radius: 7)
                VStack(alignment: .leading, spacing: 0) {
                    Text(e.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    if placement != .inline {
                        Text(e.podcastTitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Button {
                    player.toggle()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: player.isPlaying)
                        .font(.title3)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
                if placement != .inline {
                    Button {
                        player.skip(Double(skipForward))
                    } label: {
                        Image(systemName: "goforward.\(skipForward)")
                            .font(.title3)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Framåt \(skipForward) sekunder")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
            .padding(.leading, 8)
            .padding(.trailing, 6)
        }
    }
}

struct TabBar: View {
    @Binding var tab: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { t in
                Button {
                    tab = t
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon).font(.system(size: 21, weight: .semibold))
                            .scaleEffect(tab == t ? 1.08 : 1)
                            .animation(.spring(response: 0.3, dampingFraction: 0.55), value: tab)
                        Text(t.title).font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(tab == t ? Color.white : Color(white: 0.55))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .sensoryFeedback(.selection, trigger: tab)
        .background {
            Theme.bg.opacity(0.94)
                .background(.ultraThinMaterial)
                .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5) }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

struct MiniPlayer: View {
    @AppStorage("skipBack") private var skipBack = 15
    @AppStorage("skipForward") private var skipForward = 30
    @EnvironmentObject var player: Player

    var body: some View {
        if let e = player.current {
            HStack(spacing: 10) {
                Artwork(url: e.artworkURL, size: 42, radius: 6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(e.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(e.podcastTitle).font(.caption).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                }
                Spacer(minLength: 4)
                Button {
                    player.skip(-Double(skipBack))
                } label: {
                    Image(systemName: "gobackward.\(skipBack)")
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Bakåt \(skipBack) sekunder")
                Button {
                    player.toggle()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: player.isPlaying)
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isPlaying ? "Pausa" : "Spela")
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(.white)
            .padding(.leading, 7)
            .padding(.trailing, 4)
            .padding(.top, 7)
            .padding(.bottom, 9)
            .background {
                ZStack {
                    Theme.card2
                    BlurredArtwork(url: e.artworkURL, blur: 30, brightness: -0.4)
                        .opacity(0.85)
                }
            }
            .overlay(alignment: .bottom) {
                MiniProgress()
                    .frame(height: 2)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 2)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
    }
}

/// Tunn förloppsrad i miniaspelaren. Egen vy så bara den uppdateras varje halv sekund.
struct MiniProgress: View {
    @EnvironmentObject var player: Player
    @EnvironmentObject var clock: PlaybackClock

    var body: some View {
        let f = player.duration > 0 ? min(1, max(0, clock.time / player.duration)) : 0
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(Color.white).frame(width: g.size.width * f)
            }
        }
    }
}


/// Bara för skärmbilderna: en väljare under Utseende som egen skärm (pick_theme, pick_accent, pick_icon, pick_dock)
struct ShotPickerScreen: View {
    let kind: String

    var body: some View {
        NavigationStack {
            List {
                Section {
                    switch kind {
                    case "theme": ThemePicker()
                    case "accent": AccentPicker()
                    case "icon": AppIconPicker()
                    default: DockPicker()
                    }
                }
            }
            .tint(Theme.accent)
            .scrollContentBackground(.hidden)
            .background(ScreenBackground())
            .navigationTitle(I18n.t(["theme": "Tema", "accent": "Accentfärg", "icon": "Appikon"][kind] ?? "Menyrad"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
