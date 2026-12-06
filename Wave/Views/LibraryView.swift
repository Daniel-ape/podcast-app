import SwiftUI
import UIKit

enum LibraryRoute: Hashable {
    case downloads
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
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    Picker("Visa", selection: $segment) {
                        Text("Poddar").tag(LibrarySegment.pods)
                        Text(library.queue.isEmpty ? "Kö" : "Kö (\(library.queue.count))").tag(LibrarySegment.queue)
                        Text("Sparade").tag(LibrarySegment.saved)
                        Text("Historik").tag(LibrarySegment.history)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .sensoryFeedback(.selection, trigger: segment)

                    Group {
                    switch segment {
                    case .pods:
                        podsList
                    case .queue:
                        QueueList()
                    case .saved:
                        if library.saved.isEmpty {
                            EmptyState(icon: "heart", title: "Inga sparade avsnitt",
                                       text: "Tryck på hjärtat i spelaren eller välj ”Spara avsnitt” i •••-menyn.")
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(library.saved) { EpisodeRow(episode: $0) }
                            }
                            .padding(.top, 6)
                        }
                    case .history:
                        if library.history.isEmpty {
                            EmptyState(icon: "clock", title: "Ingen historik än",
                                       text: "Avsnitt du lyssnar på hamnar här.")
                        } else {
                            HStack {
                                Spacer()
                                Button("Rensa historiken") { library.clearHistoryList() }
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 16)
                                    .frame(height: 36)
                                    .background(Theme.card2, in: Capsule())
                                    .buttonStyle(PressableStyle())
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                            LazyVStack(spacing: 0) {
                                ForEach(library.history) { EpisodeRow(episode: $0) }
                            }
                        }
                    }
                    }
                    .id(segment)
                    .transition(.opacity.combined(with: .offset(y: 10)))
                    .animation(.easeOut(duration: 0.25), value: segment)
                }
                .padding(.bottom, 20)
            }
            .background(ScreenBackground())
            .toolbar(.hidden, for: .navigationBar)
            .podcastDestinations()
            .navigationDestination(for: LibraryRoute.self) { _ in DownloadsView() }
            .sheet(isPresented: $showAdmin) {
                AdminView().environmentObject(catalog).environmentObject(library).preferredColorScheme(.dark)
            }
        }
    }

    @ViewBuilder
    private var podsList: some View {
        if library.subscriptions.isEmpty {
            EmptyState(icon: "headphones", title: "Du följer inga poddar än",
                       text: "Hitta något att lyssna på under Utforska.")
        } else {
            LazyVStack(spacing: 0) {
                ForEach(library.subscriptions) { p in
                    NavigationLink(value: p) { PodcastListRow(podcast: p) }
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
            .padding(.top, 8)
        }

        if !library.downloads.isEmpty {
            NavigationLink(value: LibraryRoute.downloads) {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 68, height: 44)
                    Text("Nedladdat").font(.body.weight(.bold))
                    Spacer()
                    Text("\(library.downloads.count)").foregroundStyle(Theme.secondary)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
        }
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
