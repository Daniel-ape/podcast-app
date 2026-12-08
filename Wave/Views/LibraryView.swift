import SwiftUI
import UIKit

enum LibraryRoute: Hashable {
    case downloads, queue, saved, history
}

enum LibrarySegment: Hashable {
    case pods, queue, saved, history
}

struct LibraryView: View {
    @Namespace private var zoomNS
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @Binding var segment: LibrarySegment
    @State private var showAdmin = false
    @State private var shotQueue = false
    @EnvironmentObject var catalog: CatalogService

    var body: some View {
        ZoomStack(ns: zoomNS) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Bibliotek").font(.system(size: 28, weight: .heavy))
                        Spacer()
                        if catalog.isAdmin {
                        Button {
                            showAdmin = true
                        } label: {
                            Image(systemName: "checkmark.shield")
                                .font(.headline)
                                .frame(width: 36, height: 36)
                                .background(Theme.card2, in: Circle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("Adminpanel")
                        }
                        SettingsButton()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    // Som i Apple Podcasts: en lista med genvägar, sedan poddarna man följer
                    VStack(spacing: 0) {
                        LibraryMenuRow(icon: "list.bullet", title: "Kö", count: library.queue.count, route: .queue)
                        LibraryMenuRow(icon: "heart", title: "Sparade", count: library.saved.count, route: .saved)
                        LibraryMenuRow(icon: "arrow.down.circle", title: "Nedladdat", count: library.downloads.count, route: .downloads)
                        LibraryMenuRow(icon: "clock", title: "Historik", count: nil, route: .history, last: true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    podsGrid
                }
                .padding(.bottom, 20)
            }
            .background(ScreenBackground())
            .toolbar(.hidden, for: .navigationBar)
            .podcastDestinations()
            .navigationDestination(for: LibraryRoute.self) { LibraryPage(route: $0) }
            .navigationDestination(isPresented: $shotQueue) { LibraryPage(route: .queue) }
            .onAppear { if segment == .queue { shotQueue = true; segment = .pods } }
            .sheet(isPresented: $showAdmin) {
                AdminView().environmentObject(catalog).environmentObject(library).preferredColorScheme(.dark)
            }
        }
    }

    @ViewBuilder
    private var podsGrid: some View {
        SectionHeader("Poddar")
        if library.subscriptions.isEmpty {
            HStack(spacing: 14) {
                Image(systemName: "headphones")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Du följer inga poddar än").font(.subheadline.weight(.semibold))
                    Text("Tryck på Följ på en podd under Podcast så hamnar den här.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14, alignment: .top), GridItem(.flexible(), spacing: 14, alignment: .top)], spacing: 18) {
                ForEach(library.subscriptions) { p in
                    NavigationLink(value: p) { LibraryTile(podcast: p) }
                        .buttonStyle(PressableStyle())
                        .contextMenu {
                            Button(role: .destructive) {
                                library.toggleSubscription(p)
                            } label: {
                                Label("Sluta följa", systemImage: "minus.circle")
                            }
                        }
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

/// Rad i bibliotekets meny: ikon, namn, antal och pil
private struct LibraryMenuRow: View {
    let icon: String
    let title: String
    let count: Int?
    let route: LibraryRoute
    var last = false

    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 26)
                Text(title).font(.body).foregroundStyle(.white)
                Spacer()
                if let count, count > 0 {
                    Text("\(count)").font(.subheadline).foregroundStyle(Theme.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.3))
            }
            .frame(height: 50)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if !last { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5).padding(.leading, 40) }
            }
        }
        .buttonStyle(PressableStyle())
        .appearAnimation()
    }
}

/// Podd i bibliotekets rutnät: omslag, namn och hur många nya avsnitt
private struct LibraryTile: View {
    @EnvironmentObject var library: Library
    let podcast: Podcast

    var body: some View {
        let n = library.newCount(podcast.feedURL)
        VStack(alignment: .leading, spacing: 3) {
            Artwork(url: podcast.artworkURL, size: nil, radius: 12)
                .zoomSource(podcast.feedURL)
            Text(podcast.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                .padding(.top, 5)
            Text(n > 0 ? "\(n) ny\(n > 1 ? "a" : "") avsnitt" : podcast.author)
                .font(.caption)
                .foregroundStyle(n > 0 ? Theme.accent : Theme.secondary)
                .lineLimit(1)
        }
        .appearAnimation()
    }
}

/// Undersida i Biblioteket: kö, sparade, nedladdat eller historik
struct LibraryPage: View {
    @EnvironmentObject var library: Library
    let route: LibraryRoute

    private var title: String {
        switch route {
        case .queue: "Kö"
        case .saved: "Sparade"
        case .downloads: "Nedladdat"
        case .history: "Historik"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.system(size: 28, weight: .heavy))
                    Spacer()
                    if route == .history && !library.history.isEmpty {
                        Button("Rensa") { library.clearHistoryList() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)

                switch route {
                case .queue:
                    QueueList()
                case .saved:
                    if library.saved.isEmpty {
                        EmptyState(icon: "heart", title: "Inga sparade avsnitt",
                                   text: "Tryck på hjärtat i spelaren eller välj ”Spara avsnitt” i •••-menyn.")
                    } else {
                        LazyVStack(spacing: 0) { ForEach(library.saved) { EpisodeRow(episode: $0) } }.padding(.top, 6)
                    }
                case .history:
                    if library.history.isEmpty {
                        EmptyState(icon: "clock", title: "Ingen historik än", text: "Avsnitt du lyssnar på hamnar här.")
                    } else {
                        LazyVStack(spacing: 0) { ForEach(library.history) { EpisodeRow(episode: $0) } }.padding(.top, 6)
                    }
                case .downloads:
                    if library.downloads.isEmpty {
                        EmptyState(icon: "arrow.down.circle", title: "Inget nedladdat",
                                   text: "Tryck på pilen vid ett avsnitt för att lyssna utan internet.")
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(library.downloads) { e in
                                EpisodeRow(episode: e)
                                    .contextMenu {
                                        Button(role: .destructive) { library.deleteDownload(e) } label: {
                                            Label("Ta bort nedladdning", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .padding(.top, 6)
                    }
                }
            }
            .padding(.bottom, 20)
        }
        .background(ScreenBackground())
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PodcastListRow: View {
    @EnvironmentObject var library: Library
    let podcast: Podcast

    var body: some View {
        let n = library.newCount(podcast.feedURL)
        let count = library.episodesByFeed[podcast.feedURL]?.count ?? 0
        HStack(spacing: 14) {
            Artwork(url: podcast.artworkURL, size: 68, radius: 10)
                .zoomSource(podcast.feedURL)
            VStack(alignment: .leading, spacing: 2) {
                Text(podcast.title).font(.body.weight(.bold)).lineLimit(2)
                Text([podcast.author, count > 0 ? "\(count) avsnitt" : ""].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            if n > 0 {
                Text("\(n) ny\(n > 1 ? "a" : "")")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Theme.accent.opacity(0.16), in: Capsule())
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.white.opacity(0.3))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .appearAnimation()
    }
}

/// Kön, visad direkt i Biblioteket
struct QueueList: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let cur = player.current {
                Text("Spelas nu")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 18)
                    .padding(.bottom, 4)
                HStack(spacing: 12) {
                    CompactEpisodeRow(episode: cur)
                    Spacer()
                    if player.isPlaying {
                        Image(systemName: "waveform")
                            .foregroundStyle(Theme.accent)
                            .symbolEffect(.variableColor.iterative)
                            .accessibilityLabel("Spelas")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
            Text("Härnäst")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 4)
            if library.queue.isEmpty {
                EmptyState(icon: "list.bullet", title: "Kön är tom",
                           text: "Tryck på ••• vid ett avsnitt och välj ”Spela härnäst”.")
            } else {
                ForEach(Array(library.queue.enumerated()), id: \.element.id) { i, e in
                    HStack(spacing: 4) {
                        Button {
                            player.play(e)
                        } label: {
                            CompactEpisodeRow(episode: e)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        if i > 0 {
                            Button {
                                library.moveQueue(from: IndexSet(integer: i), to: i - 1)
                            } label: {
                                Image(systemName: "arrow.up").frame(width: 40, height: 40)
                            }
                            .buttonStyle(PressableStyle())
                            .foregroundStyle(Theme.secondary)
                            .accessibilityLabel("Flytta upp")
                        }
                        Button {
                            library.removeQueue(at: IndexSet(integer: i))
                        } label: {
                            Image(systemName: "xmark").frame(width: 40, height: 40)
                        }
                        .buttonStyle(PressableStyle())
                        .foregroundStyle(Theme.secondary)
                        .accessibilityLabel("Ta bort ur kön")
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 8)
                    .padding(.vertical, 4)
                }
            }
        }
    }
}


struct QueueView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player

    var body: some View {
        List {
            if let cur = player.current {
                Section("Spelas nu") {
                    CompactEpisodeRow(episode: cur)
                }
            }
            Section("Härnäst") {
                if library.queue.isEmpty {
                    Text("Kön är tom. Lägg till avsnitt via •••-menyn.")
                        .foregroundStyle(.secondary)
                }
                ForEach(library.queue) { e in
                    CompactEpisodeRow(episode: e)
                        .contentShape(Rectangle())
                        .onTapGesture { player.play(e) }
                }
                .onMove { library.moveQueue(from: $0, to: $1) }
                .onDelete { library.removeQueue(at: $0) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Kö")
        .toolbar {
            if !library.queue.isEmpty { EditButton() }
        }
    }
}

struct DownloadsView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player

    var body: some View {
        List {
            if library.downloads.isEmpty {
                Text("Inga nedladdade avsnitt. Tryck på pilen vid ett avsnitt för att lyssna offline.")
                    .foregroundStyle(.secondary)
            }
            ForEach(library.downloads) { e in
                CompactEpisodeRow(episode: e)
                    .contentShape(Rectangle())
                    .onTapGesture { player.play(e) }
                    .swipeActions {
                        Button(role: .destructive) {
                            library.deleteDownload(e)
                        } label: {
                            Label("Ta bort", systemImage: "trash")
                        }
                    }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Nedladdat")
    }
}

struct CompactEpisodeRow: View {
    let episode: Episode

    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: episode.artworkURL, size: 48, radius: 9)
            VStack(alignment: .leading, spacing: 2) {
                Text(episode.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(episode.podcastTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}
