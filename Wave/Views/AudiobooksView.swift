import SwiftUI

/// Ljudböcker: egen flik med utvalda böcker, nya böcker, kategorier och alla böcker
struct AudiobooksView: View {
    @Namespace private var zoomNS
    @EnvironmentObject var library: Library
    @EnvironmentObject var catalog: CatalogService
    @State private var query = ""

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    var body: some View {
        ZoomStack(ns: zoomNS) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Ljudböcker")
                        .font(.system(size: 28, weight: .heavy))
                        .padding(.horizontal, 16)
                        .padding(.top, 12)

                    Group {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                            TextField("Sök bland ljudböckerna", text: $query)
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
                        .glassButton(Theme.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                    }

                    content
                }
                .padding(.bottom, 20)
            }
            .background(ScreenBackground())
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await catalog.load(syncing: library) }
            .toolbar(.hidden, for: .navigationBar)
            .podcastDestinations()
        }
    }

    @ViewBuilder
    private var content: some View {
        let books = catalog.audiobooks
        if books.isEmpty {
            if catalog.state == .loading {
                SkeletonRows(count: 4).padding(.top, 12)
            } else {
                EmptyState(icon: "book.closed",
                           title: "Ljudböcker kommer snart",
                           text: "Här samlas ljudböcker att lyssna på. De första läggs till inom kort.")
                    .padding(.top, 40)
            }
        } else if !trimmed.isEmpty {
            let hits = books.filter { $0.title.lowercased().contains(trimmed) || $0.author.lowercased().contains(trimmed) }
            if hits.isEmpty {
                Text("Inga ljudböcker matchar \"\(query)\".")
                    .foregroundStyle(Theme.secondary)
                    .padding(16)
            } else {
                BookGrid(books: hits).padding(.top, 14)
            }
        } else {
            // Utvalda: stora omslag överst
            let top = catalog.featuredBooks.isEmpty ? Array(books.prefix(6)) : catalog.featuredBooks
            SectionHeader(catalog.featuredBooks.isEmpty ? "Nya ljudböcker" : "Utvalt")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(top) { b in
                        NavigationLink(value: b) {
                            VStack(alignment: .leading, spacing: 4) {
                                Artwork(url: b.artworkURL, size: 200, radius: 16)
                                    .zoomSource(b.feedURL)
                                Text(b.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                                    .padding(.top, 4)
                                Text(b.author.isEmpty ? I18n.t(Theme.categoryName(b.category) ?? "") : b.author)
                                    .font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                            }
                            .frame(width: 200, alignment: .leading)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, 16)
            }

            // Böcker man har börjat på
            let mine = library.subscriptions.filter(\.isAudiobook)
            if !mine.isEmpty {
                SectionHeader("Dina ljudböcker")
                BookRow(books: mine)
            }

            if !catalog.featuredBooks.isEmpty {
                SectionHeader("Nytt")
                BookRow(books: Array(books.prefix(10)))
            }

            LanguageRows(items: books, books: true)

            let cats = Dictionary(grouping: books) { Theme.categoryName($0.category) ?? "" }
                .filter { !$0.key.isEmpty && $0.value.count >= 2 }
                .sorted { $0.value.count > $1.value.count }
            ForEach(Array(cats.prefix(4)), id: \.key) { entry in
                SectionHeader(entry.key, showAll: CategoryRoute(name: entry.key, books: true))
                BookRow(books: Array(entry.value.prefix(15)))
            }

            SectionHeader("Alla ljudböcker (\(books.count))")
            BookGrid(books: books)
        }
    }
}

/// En vågrät rad med ljudböcker
struct BookRow: View {
    let books: [Podcast]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(books) { b in
                    NavigationLink(value: b) { PodcastTile(podcast: b) }
                        .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

/// Alla ljudböcker i två kolumner
private struct BookGrid: View {
    let books: [Podcast]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
            ForEach(books) { b in
                NavigationLink(value: b) {
                    VStack(alignment: .leading, spacing: 3) {
                        Artwork(url: b.artworkURL, radius: 14)
                        Text(b.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                            .padding(.top, 4)
                        Text(b.author).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                    }
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, 16)
    }
}
