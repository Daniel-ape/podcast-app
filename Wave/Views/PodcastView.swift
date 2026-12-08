import SwiftUI
import UIKit

struct PodcastView: View {
    @EnvironmentObject var library: Library
    let podcast: Podcast
    @State private var loaded: Podcast?
    @State private var loading = false
    @State private var failed = false
    @State private var shown = 40
    /// nil = standard: ljudböcker från början (kapitel 1 först), poddar nyast först
    @State private var orderChoice: Bool?
    private var oldestFirst: Bool { orderChoice ?? isBook }
    /// Katalogens val (Podcast/Ljudbok) gäller; bara om det saknas används appens gissning från flödet
    private var isBook: Bool {
        if let k = catalog.all.first(where: { $0.feedURL == podcast.feedURL })?.kind ?? podcast.kind { return k == "audiobook" }
        return info.isAudiobook
    }
    @State private var onlyUnplayed = false
    @State private var episodeQuery = ""
    @State private var confirmRemove = false
    @EnvironmentObject var catalog: CatalogService
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var player: Player

    private var listed: [Episode] {
        var l = oldestFirst ? Array(episodes.reversed()) : episodes
        if onlyUnplayed { l = l.filter { !library.isPlayed($0) } }
        let q = episodeQuery.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            l = l.filter { $0.title.lowercased().contains(q) || ($0.summary ?? "").lowercased().contains(q) }
        }
        return l
    }

    private var info: Podcast { loaded ?? library.subscriptions.first { $0.feedURL == podcast.feedURL } ?? podcast }
    private var episodes: [Episode] { library.episodesByFeed[podcast.feedURL] ?? [] }
    private var subscribed: Bool { library.isSubscribed(podcast) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Group {
                    VStack(spacing: 12) {
                        Artwork(url: info.artworkURL, size: 200, radius: 14)
                            .shadow(color: .black.opacity(0.45), radius: 24, x: 0, y: 14)
                        VStack(spacing: 3) {
                            Text(info.title)
                                .font(.title2.weight(.heavy))
                                .multilineTextAlignment(.center)
                            Text([info.author, Theme.categoryName(info.category) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondary)
                        }
                        HStack(spacing: 10) {
                            if !episodes.isEmpty {
                                Button {
                                    if let e = episodes.first(where: { !library.isPlayed($0) }) ?? episodes.first {
                                        player.play(e)
                                    }
                                } label: {
                                    Label("Spela senaste", systemImage: "play.fill")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(Theme.onAccent)
                                        .padding(.horizontal, 18)
                                        .frame(height: 44)
                                        .background(Theme.accent, in: Capsule())
                                }
                                .buttonStyle(PressableStyle())
                            }
                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { library.toggleSubscription(info) }
                            } label: {
                                Label(subscribed ? "Följer" : "Följ",
                                      systemImage: subscribed ? "checkmark" : "plus")
                                    .font(.subheadline.weight(.bold))
                                    .padding(.horizontal, 18)
                                    .frame(height: 44)
                                    .foregroundStyle(subscribed ? Theme.bg : Color.white)
                                    .contentTransition(.symbolEffect(.replace))
                                    .background {
                                        if subscribed {
                                            Capsule().fill(Color.white)
                                        } else {
                                            Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1.5)
                                        }
                                    }
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 60)
                    .padding(.bottom, 18)
                }
                .frame(maxWidth: .infinity)
                .background {
                    ZStack {
                        BlurredArtwork(url: info.artworkURL, blur: 50, brightness: -0.42)
                        LinearGradient(colors: [.clear, Theme.bg], startPoint: .center, endPoint: .bottom)
                    }
                }

                if let s = info.summary, !s.isEmpty {
                    ExpandableText(text: s)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                }

                if episodes.isEmpty {
                    if loading {
                        SkeletonRows(count: 5).padding(.top, 12)
                    } else if failed {
                        EmptyState(icon: "exclamationmark.triangle", title: "Kunde inte ladda",
                                   text: "Flödet svarade inte. Dra nedåt för att försöka igen.")
                    }
                } else {
                    SectionHeader("\(episodes.count) \(isBook ? "kapitel" : "avsnitt")")
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                        TextField(isBook ? "Sök bland kapitlen" : "Sök bland avsnitten", text: $episodeQuery)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !episodeQuery.isEmpty {
                            Button { episodeQuery = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary)
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Rensa")
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Theme.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    if let intro = library.introSkip[podcast.feedURL] {
                        Text("Hoppar över de första \(intro) sekunderna")
                            .font(.caption)
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 6)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(title: isBook ? "Senaste först" : "Nyast först", on: !oldestFirst) { orderChoice = false }
                            FilterChip(title: isBook ? "Från början" : "Äldst först", on: oldestFirst) { orderChoice = true }
                            FilterChip(title: "Ospelade", on: onlyUnplayed) { onlyUnplayed.toggle() }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 6)
                    let list = listed
                    if list.isEmpty {
                        Text(episodeQuery.isEmpty ? "Inga ospelade avsnitt." : "Inga avsnitt matchar sökningen.")
                            .foregroundStyle(Theme.secondary)
                            .padding(24)
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(Array(list.prefix(shown))) { e in
                            EpisodeRow(episode: e, showArtwork: false)
                        }
                    }
                    if list.count > shown {
                        Button("Visa fler") { shown += 40 }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 20)
                            .frame(height: 44)
                            .background(Theme.card2, in: Capsule())
                            .buttonStyle(PressableStyle())
                            .padding(.vertical, 16)
                    }
                }
            }
            .padding(.bottom, 20)
        }
        .background(Theme.bg)
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .refreshable { await load() }
        .task { await load() }
        .sensoryFeedback(.success, trigger: subscribed)
        .confirmationDialog("Ta bort \(info.title) från Athena?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Ta bort", role: .destructive) {
                Task {
                    if let p = catalog.all.first(where: { $0.feedURL == podcast.feedURL }) {
                        try? await catalog.remove(p, library: library)
                        dismiss()
                    }
                }
            }
        } message: {
            Text("Podden försvinner för alla användare.")
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        library.markAll(podcast.feedURL, played: true)
                    } label: {
                        Label("Markera alla som spelade", systemImage: "checkmark.circle")
                    }
                    Button {
                        library.markAll(podcast.feedURL, played: false)
                    } label: {
                        Label("Markera alla som ospelade", systemImage: "circle")
                    }
                    Picker(selection: Binding(
                        get: { library.introSkip[podcast.feedURL] ?? 0 },
                        set: { library.setIntroSkip(podcast.feedURL, seconds: $0) }
                    )) {
                        Text("Av").tag(0)
                        Text("15 sekunder").tag(15)
                        Text("30 sekunder").tag(30)
                        Text("60 sekunder").tag(60)
                    } label: {
                        Label("Hoppa över intro", systemImage: "forward.end")
                    }
                    .pickerStyle(.menu)
                    if subscribed {
                        Button {
                            library.toggleSubscription(info)
                        } label: {
                            Label("Sluta följa", systemImage: "minus.circle")
                        }
                    }
                    if catalog.isAdmin && catalog.contains(podcast.feedURL) {
                        Button(role: .destructive) {
                            confirmRemove = true
                        } label: {
                            Label("Ta bort från Athena (admin)", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(.black.opacity(0.35), in: Circle())
                }
                .accessibilityLabel("Fler val för podden")
            }
        }
    }

    private func load() async {
        loading = true
        failed = false
        if let r = await library.refresh(podcast) {
            loaded = r.podcast
        } else if episodes.isEmpty {
            failed = true
        }
        loading = false
    }
}

struct EpisodeView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    let episode: Episode

    private var playing: Bool { player.current?.id == episode.id && player.isPlaying }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Group {
                    VStack(spacing: 10) {
                        Artwork(url: episode.artworkURL, size: 170, radius: 12)
                            .shadow(color: .black.opacity(0.45), radius: 24, x: 0, y: 14)
                        Text(episode.podcastTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.8))
                        Text(episode.title)
                            .font(.title2.weight(.heavy))
                            .multilineTextAlignment(.center)
                        Text([episode.pubDate?.episodeLabel ?? "", episode.duration?.shortDuration ?? ""]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                        HStack(spacing: 12) {
                            Button {
                                if player.current?.id == episode.id { player.toggle() } else { player.play(episode) }
                            } label: {
                                Label(playing ? "Pausa" : (library.position(for: episode) > 10 ? "Fortsätt" : "Spela"),
                                      systemImage: playing ? "pause.fill" : "play.fill")
                                    .font(.headline)
                                    .foregroundStyle(Theme.onAccent)
                                    .frame(minWidth: 170)
                                    .frame(height: 50)
                                    .background(Theme.accent, in: Capsule())
                            }
                            .buttonStyle(PressableStyle())
                            EpisodeMenu(episode: episode, color: .white)
                                .background(Theme.card2, in: Circle())
                        }
                        .padding(.top, 6)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 60)
                    .padding(.bottom, 16)
                }
                .frame(maxWidth: .infinity)
                .background {
                    ZStack {
                        BlurredArtwork(url: episode.artworkURL, blur: 50, brightness: -0.42)
                        LinearGradient(colors: [.clear, Theme.bg], startPoint: .center, endPoint: .bottom)
                    }
                }

                Text(linkified((episode.summary ?? "").isEmpty ? "Ingen beskrivning." : (episode.summary ?? "")))
                    .font(.body)
                    .foregroundStyle(Color(white: 0.8))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
            .padding(.bottom, 20)
        }
        .background(Theme.bg)
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct FilterChip: View {
    let title: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: { withAnimation(.easeInOut(duration: 0.2)) { action() } }) {
            Tx(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 15)
                .frame(height: 36)
                .foregroundStyle(on ? Theme.bg : Color.white.opacity(0.85))
                .background(on ? Color.white : Theme.card2, in: Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Gör webbadresser i en text klickbara
func linkified(_ text: String) -> AttributedString {
    var attributed = AttributedString(text)
    guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return attributed }
    let ns = text as NSString
    for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
        guard let url = match.url,
              let range = Range(match.range, in: text),
              let lower = AttributedString.Index(range.lowerBound, within: attributed),
              let upper = AttributedString.Index(range.upperBound, within: attributed) else { continue }
        attributed[lower..<upper].link = url
    }
    return attributed
}
