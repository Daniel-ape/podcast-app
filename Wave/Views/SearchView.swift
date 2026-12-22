import SwiftUI

/// Podcast: poddarna som admin har lagt till i Wave
struct SearchView: View {
    @Namespace private var zoomNS
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @EnvironmentObject var catalog: CatalogService
    @State private var query = ""
    @ObservedObject private var charts = TopCharts.shared
    @State private var showAdmin = false
    @State private var showDiscover = false
    /// true = fliken Ljudböcker (samma layout, men med ljudböckerna)
    var books = false

    private var items: [Podcast] { books ? catalog.audiobooks : catalog.podcasts }
    private var featuredItems: [Podcast] { books ? catalog.featuredBooks : catalog.featured }

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    private var categories: [String] {
        var seen = Set<String>()
        return items.compactMap { Theme.categoryName($0.category) }.filter { seen.insert($0).inserted }
    }

    var body: some View {
        ZoomStack(ns: zoomNS) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(books ? "Ljudböcker" : "Podcast").font(.system(size: 28, weight: .heavy))
                        Spacer()
                        // Upptäck: kategorierna som stora bildkort
                        // En länk (inte ett tillstånd i den här vyn), så att hela Podcast-sidan inte ritas om
                        // när Upptäck öppnas och stängs – det var det som hackade
                        NavigationLink(value: DiscoverRoute(books: books)) {
                            HStack(spacing: 6) {
                                Image(systemName: "square.grid.2x2.fill").font(.system(size: 14, weight: .semibold))
                                Text("Upptäck").font(.system(size: 15, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .glassButton(Theme.card2, in: Capsule())
                        }
                        .buttonStyle(PressableStyle())
                        if books {
                            // Egna källor (JSON-tillägg): sök och bläddra bland böcker i dem
                            NavigationLink { SourcesBrowseView() } label: {
                                Image(systemName: "puzzlepiece.extension.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 40, height: 40)
                                    .glassButton(Theme.card2, in: Circle())
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Källor")
                        }
                        SettingsButton()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                        TextField(books ? "Sök bland ljudböckerna" : "Sök bland poddarna", text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary)
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Rensa")
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(Theme.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    content
                }
                .padding(.bottom, 20)
            }
            .defaultScrollAnchor(Shot.screen == "explore2" ? .bottom : .top)
            .background(ScreenBackground())
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await catalog.load(syncing: library) }
            .toolbar(.hidden, for: .navigationBar)
            .podcastDestinations()
            .navigationDestination(for: DiscoverRoute.self) { DiscoverView(books: $0.books) }
            .navigationDestination(isPresented: $showDiscover) { DiscoverView(books: books) }
            .onReceive(NotificationCenter.default.publisher(for: Shot.openDiscover)) { n in if (n.object as? Bool ?? false) == books { showDiscover = true } }
            .task { await catalog.load(syncing: library) }
            .sheet(isPresented: $showAdmin) {
                AdminView()
                    .environmentObject(catalog)
                    .environmentObject(library)
                    .preferredColorScheme(.dark)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch catalog.state {
        case .noBackend where items.isEmpty:
            EmptyState(icon: "safari", title: "Inga poddar än", text: "Appen är inte kopplad till databasen ännu.")
        case .loading where items.isEmpty:
            SectionHeader("Nytt i Athena")
            SkeletonRows(count: 5)
        case .error where items.isEmpty:
            EmptyState(icon: "wifi.exclamationmark", title: "Kunde inte hämta poddarna",
                       text: "Kontrollera internetanslutningen och dra nedåt för att försöka igen.")
        default:
            if items.isEmpty {
                if books {
                    EmptyState(icon: "book.closed", title: "Ljudböcker kommer snart",
                               text: "Här samlas ljudböcker att lyssna på. De första läggs till inom kort.")
                } else {
                    EmptyState(icon: "safari", title: "Inga poddar än",
                               text: catalog.isAdmin ? "Lägg till den första i adminpanelen." : "Nya poddar dyker upp här snart.")
                }
            } else if !trimmed.isEmpty {
                let hits = items.filter {
                    $0.title.lowercased().contains(trimmed) || $0.author.lowercased().contains(trimmed)
                        || (Theme.categoryName($0.category) ?? "").lowercased().contains(trimmed)
                }
                if hits.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: "Inga träffar", text: books ? "Inga ljudböcker matchar sökningen." : "Inga poddar matchar sökningen.")
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(hits) { p in
                            NavigationLink(value: p) { CatalogRow(podcast: p) }.buttonStyle(PressableStyle())
                        }
                    }
                    .padding(.top, 8)
                }
            } else {
                browse
            }
        }
    }

    /// Bläddra som i Apple Podcasts: topplista i kolumner, nya poddar och en lista med kategorier
    @ViewBuilder
    private var browse: some View {
        let pods = items
        let cats = categories

        // Utvalt av admin: stora omslag överst
        if !featuredItems.isEmpty {
            SectionHeader("Utvalt")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(featuredItems) { p in
                        NavigationLink(value: p) {
                            VStack(alignment: .leading, spacing: 4) {
                                Artwork(url: p.artworkURL, size: 200, radius: 16)
                                    .zoomSource(p.feedURL)
                                Text(p.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                                    .padding(.top, 4)
                                Text(Theme.categoryName(p.category).map(I18n.t) ?? p.author).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                            }
                            .frame(width: 200, alignment: .leading)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
        }

        // Topplistor från Apple Podcasts, som spellistor med egna omslag
        if !books { TopChartsRow() }

        SectionHeader(books ? "Ljudböcker i Athena" : "Poddar i Athena")
            .task { if !books { await TopCharts.shared.refresh() } }
        ChartPager(podcasts: pods)

        if pods.count > 6 {
            SectionHeader(books ? "Nya ljudböcker" : "Nytt i Athena")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(Array(pods.prefix(10))) { p in
                        NavigationLink(value: p) { PodcastTile(podcast: p) }
                            .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
        }

        LanguageRows(items: pods, books: books)

        if !cats.isEmpty {
            SectionHeader("Kategorier")
            VStack(spacing: 0) {
                ForEach(Array(cats.enumerated()), id: \.element) { i, c in
                    NavigationLink(value: CategoryRoute(name: c, books: books)) {
                        HStack(spacing: 14) {
                            Image(systemName: Self.style(for: c).2)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 26)
                            Tx(c).font(.body).foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.3))
                        }
                        .frame(height: 50)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if i < cats.count - 1 {
                                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5).padding(.leading, 40)
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, 16)
        }
    }

    static let browseCategories: [(String, Color, Color, String)] = [
        ("True crime", Color(red: 0.56, green: 0.13, blue: 0.21), Color(red: 0.82, green: 0.27, blue: 0.35), "magnifyingglass"),
        ("Humor", Color(red: 0.71, green: 0.33, blue: 0.11), Color(red: 0.94, green: 0.54, blue: 0.24), "face.smiling"),
        ("Nyheter", Color(red: 0.12, green: 0.37, blue: 0.66), Color(red: 0.25, green: 0.58, blue: 0.91), "newspaper"),
        ("Sport", Color(red: 0.12, green: 0.48, blue: 0.30), Color(red: 0.24, green: 0.70, blue: 0.48), "soccerball"),
        ("Historia", Color(red: 0.42, green: 0.29, blue: 0.17), Color(red: 0.66, green: 0.45, blue: 0.27), "building.columns"),
        ("Samhälle", Color(red: 0.36, green: 0.25, blue: 0.66), Color(red: 0.55, green: 0.42, blue: 0.91), "person.2"),
        ("Hälsa", Color(red: 0.06, green: 0.48, blue: 0.48), Color(red: 0.18, green: 0.70, blue: 0.66), "heart.text.square"),
        ("Teknik", Color(red: 0.18, green: 0.24, blue: 0.62), Color(red: 0.33, green: 0.41, blue: 0.88), "cpu"),
        ("Ekonomi", Color(red: 0.48, green: 0.42, blue: 0.07), Color(red: 0.72, green: 0.62, blue: 0.13), "dollarsign.circle"),
        ("Kultur", Color(red: 0.62, green: 0.18, blue: 0.48), Color(red: 0.85, green: 0.33, blue: 0.62), "theatermasks"),
        ("Lärande", .clear, .clear, "graduationcap"),
        ("Musik", .clear, .clear, "music.note"),
        ("Vetenskap", .clear, .clear, "flask"),
        ("Fritid", .clear, .clear, "sun.max"),
        ("Familj", .clear, .clear, "figure.2.and.child.holdinghands"),
        ("TV och film", .clear, .clear, "film"),
        ("Livsåskådning", .clear, .clear, "sparkles"),
        ("Fiktion", .clear, .clear, "book"),
        ("Politik", .clear, .clear, "building.columns")
    ]

    static func style(for category: String) -> (Color, Color, String) {
        if let s = browseCategories.first(where: { $0.0 == category }) { return (s.1, s.2, s.3) }
        return (Color(red: 0.23, green: 0.21, blue: 0.33), Color(red: 0.35, green: 0.33, blue: 0.50), "waveform")
    }
}

/// "Visa alla" för en rad: en kategori, eller ett språk (lang = "sv"/"fi"/"en", name = rubriken)
struct CategoryRoute: Hashable { let name: String; var books = false; var lang: String? = nil; var chart: String? = nil }

/// Topplista som i Apple Podcasts: tre poddar per kolumn, man sveper sidledes
struct ChartPager: View {
    let podcasts: [Podcast]
    var showFollow = false
    /// Visa placeringen (1, 2, 3 …) framför varje podd
    var ranked = false

    var body: some View {
        let columns = stride(from: 0, to: podcasts.count, by: 3).map { Array(podcasts[$0..<min($0 + 3, podcasts.count)]) }
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(Array(columns.enumerated()), id: \.offset) { ci, col in
                    VStack(spacing: 0) {
                        ForEach(Array(col.enumerated()), id: \.element.id) { ri, p in
                            NavigationLink(value: p) {
                                ChartRow(podcast: p, last: ri == col.count - 1, showFollow: showFollow,
                                         rank: ranked ? ci * 3 + ri + 1 : nil)
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .containerRelativeFrame(.horizontal) { w, _ in columns.count > 1 ? w - 48 : w - 32 }
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 16)
        }
        .scrollTargetBehavior(.viewAligned)
    }
}

struct ChartRow: View {
    @EnvironmentObject var library: Library
    let podcast: Podcast
    let last: Bool
    var showFollow = false
    var rank: Int? = nil

    var body: some View {
        HStack(spacing: 12) {
            if let rank {
                Text("\(rank)")
                    .font(.headline.weight(.heavy).monospacedDigit())
                    .foregroundStyle(rank <= 3 ? Theme.accent : Theme.secondary)
                    .frame(width: 24)
            }
            Artwork(url: podcast.artworkURL, size: 60, radius: 8)
                .zoomSource(podcast.feedURL)
                .overlay(alignment: .bottomTrailing) { LangBadge(code: podcast.languageCode).padding(3) }
            VStack(alignment: .leading, spacing: 2) {
                Text(podcast.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                Text([podcast.author, I18n.t(Theme.categoryName(podcast.category) ?? "")].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if showFollow {
                let on = library.isSubscribed(podcast)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { library.toggleSubscription(podcast) }
                } label: {
                    Image(systemName: on ? "checkmark" : "plus")
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: on)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(on ? Theme.onAccent : Theme.accent)
                        .frame(width: 32, height: 32)
                        .glassButton(on ? Theme.accent : Theme.accent.opacity(0.14), tint: on ? Theme.accent : Optional<Color>.none, in: Circle())
                }
                .buttonStyle(PressableStyle())
                .sensoryFeedback(.success, trigger: on)
                .accessibilityLabel(on ? "Sluta följa \(podcast.title)" : "Följ \(podcast.title)")
            } else if library.isSubscribed(podcast) {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Följer")
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5).padding(.leading, rank == nil ? 72 : 108) }
        }
        .appearAnimation()
    }
}

/// En kategori: alla poddar i den, som en lista
struct CategoryView: View {
    @EnvironmentObject var catalog: CatalogService
    @ObservedObject private var charts = TopCharts.shared
    let name: String
    var books = false
    var lang: String? = nil
    /// Topplista från Apple Podcasts (landskod)
    var chart: String? = nil

    var body: some View {
        let all = books ? catalog.audiobooks : catalog.podcasts
        let pods = chart.map { charts.lists[$0] ?? [] }
            ?? lang.map { l in all.filter { $0.languageCode == l } } ?? all.filter { Theme.categoryName($0.category) == name }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let c = TopCharts.countries.first(where: { $0.code == chart }) {
                    ChartCover(chart: c, size: 220)
                        .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 16)
                }
                Tx(name)
                    .font(.system(size: 28, weight: .heavy))
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                Text(books ? (pods.count == 1 ? "1 ljudbok" : "\(pods.count) ljudböcker") : (pods.count == 1 ? "1 podd" : "\(pods.count) poddar"))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                LazyVStack(spacing: 0) {
                    ForEach(Array(pods.enumerated()), id: \.element.id) { i, p in
                        NavigationLink(value: p) {
                            HStack(spacing: 0) {
                                if chart != nil {
                                    Text("\(i + 1)")
                                        .font(.headline.weight(.heavy).monospacedDigit())
                                        .foregroundStyle(i < 3 ? Theme.accent : Theme.secondary)
                                        .frame(width: 40)
                                }
                                CatalogRow(podcast: p)
                            }
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
            }
            .padding(.bottom, 20)
        }
        .background(ScreenBackground())
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CatalogRow: View {
    @EnvironmentObject var library: Library
    let podcast: Podcast

    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: podcast.artworkURL, size: 64, radius: 10)
                .zoomSource(podcast.feedURL)
            VStack(alignment: .leading, spacing: 2) {
                Text(podcast.title).font(.body.weight(.bold)).lineLimit(2)
                Text([podcast.author, I18n.t(Theme.categoryName(podcast.category) ?? "")].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if library.isSubscribed(podcast) {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 28, height: 28)
                    .background(Theme.accent.opacity(0.16), in: Circle())
                    .accessibilityLabel("Följer")
            } else {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.white.opacity(0.3))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .appearAnimation()
    }
}

/// Omslag för en topplista, som en spellista: landets färger, stort "Topp 50" och landets namn
struct ChartCover: View {
    let chart: TopCharts.Chart
    var size: CGFloat = 160

    private var colors: [Color] {
        switch chart.code {
        case "fi": return [Color(red: 0.0, green: 0.19, blue: 0.53), Color(red: 0.36, green: 0.62, blue: 0.98)]
        case "se": return [Color(red: 0.0, green: 0.33, blue: 0.62), Color(red: 1.0, green: 0.78, blue: 0.0)]
        case "us": return [Color(red: 0.72, green: 0.07, blue: 0.2), Color(red: 0.1, green: 0.18, blue: 0.48)]
        case "no": return [Color(red: 0.73, green: 0.05, blue: 0.18), Color(red: 0.0, green: 0.13, blue: 0.36)]
        case "dk": return [Color(red: 0.78, green: 0.06, blue: 0.18), Color(red: 0.48, green: 0.04, blue: 0.11)]
        case "is": return [Color(red: 0.01, green: 0.32, blue: 0.61), Color(red: 0.86, green: 0.12, blue: 0.21)]
        case "gb": return [Color(red: 0.0, green: 0.13, blue: 0.41), Color(red: 0.78, green: 0.06, blue: 0.18)]
        case "ca": return [Color(red: 0.85, green: 0.02, blue: 0.13), Color(red: 0.45, green: 0.03, blue: 0.08)]
        case "au": return [Color(red: 0.0, green: 0.14, blue: 0.49), Color(red: 0.0, green: 0.55, blue: 0.45)]
        default: return [Theme.navy, Theme.accent]
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            // Stor genomskinlig 50 i bakgrunden
            Text(verbatim: "50")
                .font(.system(size: size * 0.78, weight: .black))
                .foregroundStyle(.white.opacity(0.13))
                .lineLimit(1)
                .fixedSize()
                .frame(width: size, height: size, alignment: .bottomTrailing)
                .offset(x: size * 0.06, y: size * 0.12)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: size * 0.025) {
                    Image(systemName: "waveform")
                        .font(.system(size: size * 0.07, weight: .bold))
                    Text(verbatim: "ATHENA")
                        .font(.system(size: size * 0.06, weight: .heavy))
                        .tracking(size * 0.008)
                }
                .foregroundStyle(.white.opacity(0.85))
                Spacer(minLength: 0)
                Tx("Topp 50")
                    .font(.system(size: size * 0.17, weight: .black))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Tx(chart.country)
                    .font(.system(size: size * 0.09, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }
            .padding(size * 0.08)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.06, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Tx(chart.title))
    }
}

/// Raden "Topplistor": Topp 50 i Finland, Sverige och USA som spellistor (på Hem och Podcast)
struct TopChartsRow: View {
    @ObservedObject private var charts = TopCharts.shared

    var body: some View {
        // VStack (inte Group) så att .task körs även innan listorna har laddats
        VStack(alignment: .leading, spacing: 0) {
            if TopCharts.countries.contains(where: { !(charts.lists[$0.code] ?? []).isEmpty }) {
                SectionHeader("Topplistor")
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(TopCharts.countries, id: \.self) { c in
                            if let list = charts.lists[c.code], !list.isEmpty {
                                NavigationLink(value: CategoryRoute(name: c.title, chart: c.code)) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        ChartCover(chart: c, size: 160)
                                        Tx(c.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                            .padding(.top, 5)
                                        Tx("Från Apple Podcasts")
                                            .font(.caption)
                                            .foregroundStyle(Theme.secondary)
                                    }
                                    .frame(width: 160, alignment: .leading)
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
        .task { await TopCharts.shared.refresh() }
    }
}

/// Upptäck: alla kategorier som stora bildkort i två kolumner, som Bläddra i Apple Music.
/// Varje kort visar omslaget från en podd i kategorin, färgat med kategorins egen färg.
struct DiscoverView: View {
    @EnvironmentObject var catalog: CatalogService
    @Environment(\.dismiss) private var dismiss
    var books = false

    /// Korten räknas fram en gång (i bakgrunden) och sparas, så att sidan öppnas direkt nästa gång
    @State private var cards: [DiscoverItem] = []
    private static var cache: [Bool: (count: Int, cards: [DiscoverItem])] = [:]

    private func buildCards() async {
        let items = books ? catalog.audiobooks : catalog.podcasts
        if let hit = Self.cache[books], hit.count == items.count { cards = hit.cards; return }
        let featured = Set((books ? catalog.featuredBooks : catalog.featured).map(\.feedURL))
        let built = await Task.detached(priority: .userInitiated) { DiscoverView.makeCards(items, featured: featured) }.value
        Self.cache[books] = (items.count, built)
        cards = built
    }

    /// Kategorierna med flest poddar först, och den podd vars omslag syns på kortet
    nonisolated private static func makeCards(_ items: [Podcast], featured: Set<String>) -> [DiscoverItem] {
        var groups: [String: [Podcast]] = [:]
        var order: [String] = []
        for p in items {
            guard let c = Theme.categoryName(p.category) else { continue }
            if groups[c] == nil { order.append(c) }
            groups[c, default: []].append(p)
        }
        var used = Set<String>()
        return order
            .sorted { (groups[$0]?.count ?? 0) > (groups[$1]?.count ?? 0) }
            .compactMap { c in
                guard let list = groups[c] else { return nil }
                // Helst ett utvalt omslag, och inte samma omslag på två kort
                let pick = list.first { featured.contains($0.feedURL) && !used.contains($0.feedURL) }
                    ?? list.first { !used.contains($0.feedURL) } ?? list[0]
                used.insert(pick.feedURL)
                return DiscoverItem(name: c, cover: pick)
            }
    }

    // Två kolumner på iPhone, fler på iPad
    private let columns = [GridItem(.adaptive(minimum: 160, maximum: 320), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .glassButton(Theme.card2, in: Circle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("Tillbaka")
                    Text("Upptäck").font(.system(size: 28, weight: .heavy))
                    Spacer()
                }
                .padding(.top, 12)

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(cards) { card in
                        NavigationLink(value: CategoryRoute(name: card.name, books: books)) {
                            DiscoverCard(name: card.name, cover: card.cover)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 120)
        }
        .background(ScreenBackground())
        .toolbar(.hidden, for: .navigationBar)
        .task { await buildCards() }
    }
}

/// Öppnar Upptäck (Podcast eller Ljudböcker)
struct DiscoverRoute: Hashable { let books: Bool }

struct DiscoverItem: Identifiable {
    var id: String { name }
    let name: String
    let cover: Podcast
}

/// Ett kort i Upptäck: omslaget fyller kortet, kategorins färg tonar in nerifrån och namnet står längst ner
struct DiscoverCard: View {
    let name: String
    let cover: Podcast

    var body: some View {
        let tint = DiscoverCard.tint(for: name)
        Color.clear
            .aspectRatio(1.3, contentMode: .fit)
            .overlay {
                RemoteImage(url: cover.artworkURL, maxPixel: 400) {
                    LinearGradient(colors: [tint.opacity(0.6), tint], startPoint: .top, endPoint: .bottom)
                }
            }
            .overlay {
                // Färgton över hela bilden och mörkare nertill så texten syns
                LinearGradient(stops: [
                    .init(color: tint.opacity(0.25), location: 0),
                    .init(color: tint.opacity(0.55), location: 0.5),
                    .init(color: tint.mix(with: .black, by: 0.45).opacity(0.95), location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                Tx(name)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// Kategorins egen färg, eller en färg ur paletten för kategorier utan egen
    static func tint(for category: String) -> Color {
        let own = SearchView.style(for: category).0
        if SearchView.browseCategories.contains(where: { $0.0 == category && $0.1 != .clear }) { return own }
        let palette: [Color] = [
            Color(red: 0.42, green: 0.20, blue: 0.62), Color(red: 0.12, green: 0.42, blue: 0.62),
            Color(red: 0.62, green: 0.30, blue: 0.14), Color(red: 0.14, green: 0.48, blue: 0.40),
            Color(red: 0.58, green: 0.16, blue: 0.36), Color(red: 0.22, green: 0.30, blue: 0.66),
            Color(red: 0.50, green: 0.42, blue: 0.12),
        ]
        let h = category.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xffff }
        return palette[h % palette.count]
    }
}
