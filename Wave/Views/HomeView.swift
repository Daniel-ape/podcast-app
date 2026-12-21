import SwiftUI

struct HomeView: View {
    @Namespace private var zoomNS
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @EnvironmentObject var catalog: CatalogService
    var selectTab: (AppTab) -> Void
    @State private var category = "Alla"
    @State private var heroIndex = 0
    @State private var showSettings = false
    @AppStorage("userName") private var userName = ""
    @AppStorage("dismissedAnnouncement") private var dismissedAnnouncement = ""

    private var categories: [String] {
        var seen = Set<String>()
        var out = ["Alla"]
        for p in library.subscriptions {
            if let c = Theme.categoryName(p.category), !seen.contains(c) {
                seen.insert(c)
                out.append(c)
            }
        }
        return out
    }

    private var pods: [Podcast] {
        let subs = library.subscriptions.filter { !$0.isAudiobook }
        return category == "Alla" ? subs : subs.filter { Theme.categoryName($0.category) == category }
    }

    private var latest: [Episode] {
        pods.flatMap { Array((library.episodesByFeed[$0.feedURL] ?? []).prefix(15)) }
            .sorted { ($0.pubDate ?? .distantPast) > ($1.pubDate ?? .distantPast) }
    }

    /// Upp till fem nya avsnitt, ett per podd
    private func heroes(from eps: [Episode]) -> [Episode] {
        var seen = Set<String>()
        var out: [Episode] = []
        for e in eps where out.count < 5 {
            if seen.contains(e.podcastFeed) || library.isPlayed(e) { continue }
            seen.insert(e.podcastFeed)
            out.append(e)
        }
        if out.isEmpty, let first = eps.first { out.append(first) }
        return out
    }

    private var newTotal: Int {
        library.subscriptions.reduce(0) { $0 + library.newCount($1.feedURL) }
    }

    var body: some View {
        ZoomStack(ns: zoomNS) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    header

                    // Meddelande från Athena (admin), tills man stänger det
                    if let a = catalog.announcement, a.active, !a.message.isEmpty,
                       dismissedAnnouncement != (a.updated_at ?? a.message) {
                        AnnouncementBanner(text: a.message) {
                            withAnimation(.easeInOut(duration: 0.25)) { dismissedAnnouncement = a.updated_at ?? a.message }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if library.subscriptions.isEmpty {
                        WelcomeView(onExplore: { selectTab(.search) }, onBooks: { selectTab(.books) })
                    } else {
                        if categories.count > 2 { chips }

                        let eps = latest
                        let heroList = heroes(from: eps)
                        if heroList.isEmpty {
                            Skeleton(height: 200, radius: 18)
                                .padding(.horizontal, 16)
                                .padding(.top, 16)
                        } else {
                            TabView(selection: $heroIndex) {
                                ForEach(Array(heroList.enumerated()), id: \.element.id) { i, e in
                                    HeroCard(episode: e)
                                        .padding(.horizontal, 16)
                                        .tag(i)
                                }
                            }
                            .tabViewStyle(.page(indexDisplayMode: heroList.count > 1 ? .always : .never))
                            .frame(height: heroList.count > 1 ? 236 : 210)
                            .padding(.top, 14)
                        }

                        let feeds = Set(pods.map { $0.feedURL })
                        let cont = library.inProgress.filter { category == "Alla" || feeds.contains($0.podcastFeed) }
                        if !cont.isEmpty {
                            SectionHeader("Fortsätt lyssna")
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 12) {
                                    ForEach(cont) { ContinueCard(episode: $0) }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        SectionHeader("Dina poddar", kind: .podcast, actionTitle: "Visa alla") { selectTab(.library) }
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(pods) { p in
                                    let n = library.newCount(p.feedURL)
                                    NavigationLink(value: p) {
                                        PodcastTile(podcast: p, badge: n > 0 ? "\(n) ny\(n > 1 ? "a" : "")" : nil)
                                    }
                                    .buttonStyle(PressableStyle())
                                }
                            }
                            .padding(.horizontal, 16)
                        }

                        // Topp 50 i Finland, Sverige och USA
                        TopChartsRow()

                        // Poddar som admin har lagt till och som man inte följer än
                        let fresh = catalog.podcasts.filter { !library.isSubscribed($0) }.prefix(10)
                        if !fresh.isEmpty {
                            SectionHeader("Nytt i Athena", kind: .podcast, actionTitle: "Visa alla") { selectTab(.search) }
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(alignment: .top, spacing: 12) {
                                    ForEach(Array(fresh)) { p in
                                        NavigationLink(value: p) { PodcastTile(podcast: p) }
                                            .buttonStyle(PressableStyle())
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        // Ljudböcker: de man lyssnar på först, sedan nya
                        let books = catalog.audiobooks
                        if !books.isEmpty {
                            let mine = library.subscriptions.filter(\.isAudiobook)
                            let rest = books.filter { !library.isSubscribed($0) }
                            SectionHeader(mine.isEmpty ? "Nya ljudböcker" : "Ljudböcker", kind: .audiobook, actionTitle: "Visa alla") { selectTab(.books) }
                            BookRow(books: Array((mine + rest).prefix(12)))
                        }

                        // Poddar man inte följer än, sorterade efter språk
                        LanguageRows(items: catalog.podcasts.filter { !library.isSubscribed($0) }, limit: 12)

                        SectionHeader("Senaste avsnitt")
                        if eps.isEmpty {
                            SkeletonRows()
                        } else {
                            let shown = Array(eps.prefix(60))
                            ForEach(Array(shown.enumerated()), id: \.element.id) { i, e in
                                let group = e.pubDate?.dayGroup ?? "Tidigare"
                                if i == 0 || (shown[i - 1].pubDate?.dayGroup ?? "Tidigare") != group {
                                    Tx(group)
                                        .font(.footnote.weight(.bold))
                                        .foregroundStyle(Theme.secondary)
                                        .padding(.horizontal, 16)
                                        .padding(.top, 14)
                                        .padding(.bottom, 2)
                                }
                                EpisodeRow(episode: e)
                            }
                        }
                    }
                }
                .padding(.bottom, 20)
            }
            .background(ScreenBackground())
            .refreshable { await library.refreshAll() }
            .toolbar(.hidden, for: .navigationBar)
            .podcastDestinations()
            .task { await library.refreshAll() }
            .onReceive(NotificationCenter.default.publisher(for: Shot.openSettings)) { _ in showSettings = true }
            .fullScreenCover(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(library)
                    .environmentObject(player)
                    .environmentObject(catalog)
                    .preferredColorScheme(.dark)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Hem")
                    .font(.system(size: 28, weight: .heavy))
                if !library.subscriptions.isEmpty {
                    HStack(spacing: 6) {
                        if newTotal > 0 {
                            Circle().fill(Theme.accent).frame(width: 7, height: 7)
                        }
                        Text(verbatim: newTotal > 0
                             ? I18n.t(newTotal == 1 ? "# nytt avsnitt den här veckan" : "# nya avsnitt den här veckan").replacingOccurrences(of: "#", with: newTotal.formatted())
                             : I18n.t("Du är ikapp med allt"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(newTotal > 0 ? Color(white: 0.85) : Theme.secondary)
                    }
                }
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .glassButton(Theme.card2, in: Circle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Inställningar")
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
                ForEach(categories, id: \.self) { c in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            category = c
                            heroIndex = 0
                        }
                    } label: {
                        Tx(c)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 15)
                            .frame(height: 36)
                            .foregroundStyle(category == c ? Theme.bg : Color.white.opacity(0.85))
                            .glassButton(category == c ? Color.white : Theme.card2, tint: category == c ? Color.white : Optional<Color>.none, in: Capsule())
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 12)
    }
}

/// Startsidan innan man följer något: kort välkomsttext och poddar att börja med (som Apple Podcasts)
struct WelcomeView: View {
    @EnvironmentObject var catalog: CatalogService
    var onExplore: () -> Void
    var onBooks: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if catalog.podcasts.isEmpty {
                SectionHeader("Populärt i Athena", kind: .podcast)
                SkeletonRows(count: 3)
            } else {
                SectionHeader("Populärt i Athena", kind: .podcast, actionTitle: "Visa alla", action: onExplore)
                ChartPager(podcasts: catalog.featured + catalog.podcasts.filter { $0.featured != true }, showFollow: true)

                // Topp 50 i Finland, Sverige och USA
                TopChartsRow()

                let cats = Dictionary(grouping: catalog.podcasts) { Theme.categoryName($0.category) ?? "" }
                    .filter { !$0.key.isEmpty && $0.value.count >= 2 }
                    .sorted { $0.value.count > $1.value.count }
                if !catalog.audiobooks.isEmpty {
                    SectionHeader("Nya ljudböcker", kind: .audiobook, actionTitle: "Visa alla", action: onBooks)
                    BookRow(books: Array(catalog.audiobooks.prefix(12)))
                }

                LanguageRows(items: catalog.podcasts, limit: 12)

                ForEach(Array(cats.prefix(3)), id: \.key) { entry in
                    SectionHeader(entry.key, kind: .podcast, showAll: CategoryRoute(name: entry.key))
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(Array(entry.value.prefix(15))) { p in
                                NavigationLink(value: p) { PodcastTile(podcast: p) }
                                    .buttonStyle(PressableStyle())
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }
}

struct HeroCard: View {
    @EnvironmentObject var library: Library
    let episode: Episode

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            NavigationLink(value: episode) {
                ZStack(alignment: .topTrailing) {
                    BlurredArtwork(url: episode.artworkURL, blur: 28, brightness: -0.3)
                    HStack(alignment: .bottom, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(library.isNew(episode) ? "NYTT AVSNITT" : "SENASTE AVSNITT")
                                .font(.caption2.weight(.bold))
                                .tracking(1)
                                .foregroundStyle(.white.opacity(0.75))
                            Text(episode.title)
                                .font(.title3.weight(.heavy))
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                            Text(episode.podcastTitle + (episode.duration.map { " · " + $0.shortDuration } ?? ""))
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.78))
                                .lineLimit(1)
                            Color.clear.frame(width: 44, height: 44)
                                .padding(.top, 8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 112)
                    }
                    .padding(16)
                    .frame(maxHeight: .infinity, alignment: .bottom)

                    Artwork(url: episode.artworkURL, size: 106, radius: 12)
                        .shadow(color: .black.opacity(0.45), radius: 16, x: 0, y: 10)
                        .padding(16)
                }
                .foregroundStyle(.white)
                .frame(height: 200)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .zoomSource(episode.id)
            }
            .buttonStyle(PressableStyle())

            RoundPlayButton(episode: episode, size: 44, white: true)
                .padding(16)
        }
        .frame(height: 200)
    }
}

struct ContinueCard: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    let episode: Episode

    var body: some View {
        Button {
            player.play(episode)
        } label: {
            HStack(spacing: 10) {
                Artwork(url: episode.artworkURL, size: 58, radius: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(episode.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(episode.podcastTitle + " · " + remainingLabel(episode, library: library, player: player))
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                    ProgressView(value: fraction)
                        .tint(Theme.accent)
                        .padding(.top, 6)
                }
            }
            .padding(8)
            .frame(width: 250, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }

    private var fraction: Double {
        guard let d = episode.duration, d > 0 else { return 0.3 }
        return min(1, library.position(for: episode) / d)
    }
}
