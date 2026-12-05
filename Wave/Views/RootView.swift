import SwiftUI

enum AppTab: CaseIterable {
    case home, search, library

    var title: String {
        switch self {
        case .home: return "Hem"
        case .search: return "Utforska"
        case .library: return "Bibliotek"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "safari"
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
    @State private var libSegment: LibrarySegment = .pods
    @Environment(\.scenePhase) private var scenePhase
    @State private var lastRefresh = Date()
    @AppStorage("onboarded") private var onboarded = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.bg.ignoresSafeArea()

            ZStack {
                HomeView(selectTab: { tab = $0 })
                    .opacity(tab == .home ? 1 : 0)
                    .offset(y: tab == .home ? 0 : 10)
                    .allowsHitTesting(tab == .home)
                SearchView()
                    .opacity(tab == .search ? 1 : 0)
                    .offset(y: tab == .search ? 0 : 10)
                    .allowsHitTesting(tab == .search)
                LibraryView(segment: $libSegment)
                    .opacity(tab == .library ? 1 : 0)
                    .offset(y: tab == .library ? 0 : 10)
                    .allowsHitTesting(tab == .library)
            }
            .animation(.easeOut(duration: 0.24), value: tab)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: player.current == nil ? 60 : 124)
            }

            VStack(spacing: 6) {
                if player.current != nil {
                    MiniPlayer()
                        .padding(.horizontal, 8)
                        .onTapGesture { showPlayer = true }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                TabBar(tab: $tab)
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: player.current?.id)
        }
        .onChange(of: scenePhase) { _, phase in
            // Hämta nya avsnitt när appen öppnas igen efter en stund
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
        }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { if !$0 { onboarded = true } })) {
            OnboardingView {
                onboarded = true
                if library.subscriptions.isEmpty { tab = .search }
            }
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showPlayer) {
            NowPlayingView(onOpenQueue: {
                showPlayer = false
                libSegment = .queue
                tab = .library
            })
            .environmentObject(library)
            .environmentObject(player)
            .tint(Theme.accent)
            .preferredColorScheme(.dark)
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
                    Color(red: 0.16, green: 0.14, blue: 0.20)
                    BlurredArtwork(url: e.artworkURL, blur: 30, brightness: -0.4)
                }
            }
            .overlay(alignment: .bottom) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.18))
                        Capsule().fill(Color.white).frame(width: g.size.width * player.fraction)
                    }
                }
                .frame(height: 2)
                .padding(.horizontal, 8)
                .padding(.bottom, 2)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
    }
}
