import SwiftUI

/// Utforska: poddarna som admin har lagt till i Wave
struct SearchView: View {
    @Namespace private var zoomNS
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @EnvironmentObject var catalog: CatalogService
    @State private var query = ""
    @State private var category: String?
    @State private var showAdmin = false

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    private var categories: [String] {
        var seen = Set<String>()
        return catalog.podcasts.compactMap { Theme.categoryName($0.category) }.filter { seen.insert($0).inserted }
    }

    var body: some View {
        ZoomStack(ns: zoomNS) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Utforska").font(.system(size: 28, weight: .heavy))
                        Spacer()
                        if catalog.isAdmin {
                            Button { showAdmin = true } label: {
                                Image(systemName: "checkmark.shield")
                                    .font(.headline)
                                    .frame(width: 36, height: 36)
                                    .background(Theme.card2, in: Circle())
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Adminpanel")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                        TextField("Sök bland poddarna", text: $query)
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
        case .noBackend where catalog.podcasts.isEmpty:
            EmptyState(icon: "safari", title: "Inga poddar än", text: "Appen är inte kopplad till databasen ännu.")
        case .loading where catalog.podcasts.isEmpty:
            SectionHeader("Nytt i Athena")
            SkeletonRows(count: 5)
        case .error where catalog.podcasts.isEmpty:
            EmptyState(icon: "wifi.exclamationmark", title: "Kunde inte hämta poddarna",
                       text: "Kontrollera internetanslutningen och dra nedåt för att försöka igen.")
        default:
            if catalog.podcasts.isEmpty {
                EmptyState(icon: "safari", title: "Inga poddar än",
                           text: catalog.isAdmin ? "Lägg till den första i adminpanelen." : "Nya poddar dyker upp här snart.")
            } else if !trimmed.isEmpty {
                let hits = catalog.podcasts.filter {
                    $0.title.lowercased().contains(trimmed) || $0.author.lowercased().contains(trimmed)
                        || (Theme.categoryName($0.category) ?? "").lowercased().contains(trimmed)
                }
                if hits.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: "Inga träffar", text: "Inga poddar matchar sökningen.")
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

    @ViewBuilder
    private var browse: some View {
        let cats = categories
        let list = category.map { c in catalog.podcasts.filter { Theme.categoryName($0.category) == c } } ?? catalog.podcasts

        if cats.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Alla", on: category == nil) { category = nil }
                    ForEach(cats, id: \.self) { c in
                        FilterChip(title: c, on: category == c) { category = c }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.top, 12)
        }

        if category == nil {
            SectionHeader("Nytt i Athena")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(catalog.podcasts.prefix(10))) { p in
                        NavigationLink(value: p) {
                            PodcastTile(podcast: p, badge: library.isSubscribed(p) ? "Följer" : nil)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, 16)
            }

            if cats.count > 1 {
                SectionHeader("Kategorier")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(cats, id: \.self) { c in
                        let pods = catalog.podcasts.filter { Theme.categoryName($0.category) == c }
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { category = c }
                        } label: {
                            CategoryCard(name: c, icon: Self.style(for: c).2, podcasts: pods)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
        }

        HStack(alignment: .firstTextBaseline) {
            Text(category ?? "Alla poddar").font(.title3.weight(.bold))
            Spacer()
            Text("\(list.count) st").font(.footnote).foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 8)

        LazyVStack(spacing: 0) {
            ForEach(list) { p in
                NavigationLink(value: p) { CatalogRow(podcast: p) }.buttonStyle(PressableStyle())
            }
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

/// Kategorikort i Utforska: omslaget till höger tonar in i marinblått, text och guldikon till vänster
struct CategoryCard: View {
    let name: String
    let icon: String
    let podcasts: [Podcast]

    var body: some View {
        ZStack(alignment: .leading) {
            Theme.card
            if let cover = podcasts.first {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Artwork(url: cover.artworkURL, size: 104, radius: 0)
                }
            }
            LinearGradient(stops: [.init(color: Theme.card, location: 0),
                                   .init(color: Theme.card, location: 0.38),
                                   .init(color: Theme.card.opacity(0.75), location: 0.58),
                                   .init(color: Theme.card.opacity(0), location: 0.9)],
                           startPoint: .leading, endPoint: .trailing)
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Spacer(minLength: 6)
                Text(name)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(podcasts.count == 1 ? "1 podd" : "\(podcasts.count) poddar")
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
                    .padding(.top, 1)
            }
            .padding(13)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 104)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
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
                Text([podcast.author, Theme.categoryName(podcast.category) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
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
