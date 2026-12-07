import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Inloggning för admin (e-post och lösenord)
struct AdminLoginView: View {
    @EnvironmentObject var catalog: CatalogService
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var errorText: String?
    var onSuccess: () -> Void = {}

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Logga in med ditt admin-konto för att lägga till och ta bort poddar i Athena.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .padding(.bottom, 4)
                field(icon: "envelope", content: AnyView(
                    TextField("E-post", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                ))
                field(icon: "lock", content: AnyView(
                    SecureField("Lösenord", text: $password)
                        .textContentType(.password)
                        .onSubmit { Task { await login() } }
                ))
                if let errorText {
                    Text(errorText).font(.footnote).foregroundStyle(.red)
                }
                Button {
                    Task { await login() }
                } label: {
                    ZStack {
                        if busy { ProgressView().tint(.white) } else { Text("Logga in").font(.headline) }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(Theme.onAccent)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .disabled(busy)
                .padding(.top, 6)
                Spacer()
            }
            .padding(20)
            .background(Theme.bg)
            .navigationTitle("Admin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() } }
            }
            .onChange(of: email) { _, _ in errorText = nil }
            .onChange(of: password) { _, _ in errorText = nil }
        }
        .presentationDetents([.medium, .large])
    }

    private func field(icon: String, content: AnyView) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(Theme.secondary).frame(width: 22)
            content
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(Theme.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(errorText == nil ? Color.clear : Color.red.opacity(0.7), lineWidth: 1.5))
    }

    private func login() async {
        let e = email.trimmingCharacters(in: .whitespaces)
        guard !e.isEmpty, !password.isEmpty else { errorText = "Fyll i e-post och lösenord."; return }
        busy = true
        defer { busy = false }
        do {
            try await catalog.login(email: e, password: password)
            onSuccess()
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

/// Adminpanelen: lista, lägg till och ta bort poddar i Wave
struct AdminView: View {
    @EnvironmentObject var catalog: CatalogService
    @EnvironmentObject var library: Library
    @Environment(\.dismiss) private var dismiss
    @State private var showAdd = false
    @State private var selecting = false
    @State private var selected = Set<String>()
    @State private var confirmBulk = false
    @State private var removing = false
    @State private var toRemove: Podcast?
    @State private var message: String?
    @State private var showImporter = false
    @State private var importProgress: (done: Int, total: Int)?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.title2)
                            .frame(width: 48, height: 48)
                            .background(Color.white.opacity(0.12), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(catalog.podcasts.count)").font(.system(size: 28, weight: .heavy))
                            Text("poddar i Athena · \(catalog.adminEmail)")
                                .font(.footnote)
                                .foregroundStyle(Color(white: 0.8))
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(LinearGradient(colors: [Color(red: 0.16, green: 0.13, blue: 0.31), Color(red: 0.29, green: 0.12, blue: 0.23)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                    Button {
                        showAdd = true
                    } label: {
                        Label("Lägg till podd", systemImage: "plus")
                            .font(.headline)
                            .foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 0, trailing: 0))

                    if let importProgress {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(importProgress.total == 0 ? "Läser filen…" : "Importerar \(importProgress.done) av \(importProgress.total)…")
                                .font(.subheadline.weight(.semibold))
                            ProgressView(value: Double(importProgress.done), total: Double(max(importProgress.total, 1)))
                                .tint(Theme.accent)
                        }
                        .padding(14)
                        .background(Theme.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                    } else {
                        Button {
                            showImporter = true
                        } label: {
                            Label("Importera OPML-fil", systemImage: "square.and.arrow.down")
                                .font(.headline)
                                .foregroundStyle(Theme.accent2)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(PressableStyle())
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                    }
                } footer: {
                    Text("En OPML-fil är en poddlista som kan exporteras från de flesta poddappar. Alla poddar i filen läggs till i Athena.")
                }

                Section {
                    if catalog.podcasts.isEmpty {
                        Text("Inga poddar än. Tryck på ”Lägg till podd”.").foregroundStyle(Theme.secondary)
                    }
                    if selecting && !catalog.podcasts.isEmpty {
                        Button {
                            if selected.count == catalog.podcasts.count { selected.removeAll() }
                            else { selected = Set(catalog.podcasts.map(\.feedURL)) }
                        } label: {
                            Text(selected.count == catalog.podcasts.count ? "Avmarkera alla" : "Välj alla \(catalog.podcasts.count)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    ForEach(catalog.podcasts) { p in
                        let isOn = selected.contains(p.feedURL)
                        HStack(spacing: 12) {
                            if selecting {
                                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isOn ? Theme.accent : Color.white.opacity(0.35))
                            }
                            Artwork(url: p.artworkURL, size: 52, radius: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.title).font(.subheadline.weight(.bold)).lineLimit(2)
                                Text([p.author, Theme.categoryName(p.category) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(Theme.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if !selecting {
                                Button {
                                    toRemove = p
                                } label: {
                                    Image(systemName: "trash").foregroundStyle(.red).frame(width: 40, height: 40)
                                }
                                .buttonStyle(PressableStyle())
                                .accessibilityLabel("Ta bort \(p.title)")
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            guard selecting else { return }
                            if isOn { selected.remove(p.feedURL) } else { selected.insert(p.feedURL) }
                        }
                        .accessibilityAddTraits(selecting && isOn ? .isSelected : [])
                    }
                } header: {
                    HStack {
                        Text("Poddar i Athena (\(catalog.podcasts.count))")
                        Spacer()
                        if !catalog.podcasts.isEmpty {
                            Button(selecting ? "Avbryt" : "Välj flera") {
                                withAnimation(.easeInOut(duration: 0.2)) { selecting.toggle(); selected.removeAll() }
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .textCase(nil)
                        }
                    }
                } footer: {
                    Text("Alla användare ser poddarna här. Tryck på ”Välj flera” för att ta bort många på en gång.")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .safeAreaInset(edge: .bottom) {
                if selecting && !selected.isEmpty {
                    Button {
                        confirmBulk = true
                    } label: {
                        HStack(spacing: 8) {
                            if removing { ProgressView().tint(.white) } else { Image(systemName: "trash") }
                            Text(removing ? "Tar bort…" : "Ta bort \(selected.count) \(selected.count == 1 ? "podd" : "poddar")")
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color(red: 0.85, green: 0.27, blue: 0.23), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(removing)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .confirmationDialog("Ta bort \(selected.count) \(selected.count == 1 ? "podd" : "poddar") från Athena?",
                                isPresented: $confirmBulk, titleVisibility: .visible) {
                Button("Ta bort \(selected.count)", role: .destructive) {
                    let pods = catalog.podcasts.filter { selected.contains($0.feedURL) }
                    removing = true
                    Task {
                        do {
                            try await catalog.removeMany(pods, library: library)
                            selected.removeAll()
                            selecting = false
                        } catch {
                            message = "Kunde inte ta bort alla: \(error.localizedDescription)"
                        }
                        removing = false
                    }
                }
            } message: {
                Text("Poddarna försvinner för alla användare. Det går inte att ångra.")
            }
            .onAppear {
                if Shot.screen == "adminselect" {
                    selecting = true
                    selected = Set(catalog.podcasts.prefix(3).map(\.feedURL))
                }
            }
            .navigationTitle("Adminpanel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.fontWeight(.bold) }
            }
            .sheet(isPresented: $showAdd) {
                AdminAddView().environmentObject(catalog).preferredColorScheme(.dark)
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [UTType(filenameExtension: "opml"), .xml, .data].compactMap { $0 }) { result in
                guard case .success(let url) = result else { return }
                Task { await runImport(url) }
            }
            .confirmationDialog(toRemove.map { "Ta bort \($0.title) från Athena?" } ?? "",
                                isPresented: Binding(get: { toRemove != nil }, set: { if !$0 { toRemove = nil } }),
                                titleVisibility: .visible) {
                Button("Ta bort", role: .destructive) {
                    guard let p = toRemove else { return }
                    Task {
                        do {
                            try await catalog.remove(p, library: library)
                        } catch {
                            message = "Kunde inte ta bort: \(error.localizedDescription)"
                        }
                    }
                }
            } message: {
                Text("Podden försvinner för alla användare. Det går inte att ångra.")
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func runImport(_ url: URL) async {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            message = "Kunde inte öppna filen."
            return
        }
        importProgress = (0, 0)
        defer { importProgress = nil }
        do {
            let r = try await catalog.importOPML(data) { done, total in
                Task { @MainActor in importProgress = (done, total) }
            }
            if r.total == 0 {
                message = "Hittade inga poddar i filen. Kontrollera att det är en OPML-fil."
                return
            }
            var lines = ["\(r.added) nya poddar lades till."]
            if r.existed > 0 { lines.append("\(r.existed) fanns redan i Athena.") }
            if !r.failed.isEmpty {
                let names = r.failed.prefix(5).joined(separator: ", ")
                lines.append("\(r.failed.count) gick inte att läsa: \(names)\(r.failed.count > 5 ? " m.fl." : "")")
            }
            message = lines.joined(separator: "\n")
        } catch {
            message = "Importen misslyckades: \(error.localizedDescription)"
        }
    }
}

/// Lägg till podd: sök i Apple Podcasts eller klistra in en RSS-länk
struct AdminAddView: View {
    @EnvironmentObject var catalog: CatalogService
    @Environment(\.dismiss) private var dismiss

    enum Mode: Hashable { case search, rss }
    @State private var mode: Mode = .search
    @State private var query = ""
    @State private var results: [Podcast]?
    @State private var searching = false
    @State private var rss = ""
    @State private var preview: FeedParser.Result?
    @State private var fetching = false
    @State private var adding: String?
    @State private var errorText: String?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("Sätt", selection: $mode) {
                    Text("Sök podd").tag(Mode.search)
                    Text("RSS-länk").tag(Mode.rss)
                }
                .pickerStyle(.segmented)

                if mode == .search { searchPane } else { rssPane }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Theme.bg)
            .navigationTitle("Lägg till podd")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Stäng") { dismiss() } }
            }
            .alert(errorText ?? "", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private var searchPane: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                TextField("Sök i Apple Podcasts", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { runSearch(immediately: true) }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Theme.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onChange(of: query) { _, _ in runSearch(immediately: false) }

            ScrollView {
                LazyVStack(spacing: 0) {
                    if searching {
                        SkeletonRows(count: 3)
                    } else if let results {
                        if results.isEmpty {
                            Text("Inga träffar.").foregroundStyle(Theme.secondary).padding(.top, 20)
                        }
                        ForEach(results) { p in
                            HStack(spacing: 12) {
                                Artwork(url: p.artworkURL, size: 52, radius: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.title).font(.subheadline.weight(.bold)).lineLimit(2)
                                    Text([p.author, Theme.categoryName(p.category) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                                }
                                Spacer()
                                addButton(for: p)
                            }
                            .padding(.vertical, 8)
                        }
                    } else {
                        Text("Sök efter en podd och tryck på Lägg till.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondary)
                            .padding(.top, 20)
                    }
                }
            }
        }
    }

    private var rssPane: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "link").foregroundStyle(Theme.secondary)
                TextField("https://exempel.se/feed.xml", text: $rss)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await fetchFeed() } }
            }
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(Theme.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack(spacing: 10) {
                PasteButton(payloadType: String.self) { strings in
                    let s = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    Task { @MainActor in rss = s }
                }
                .buttonBorderShape(.capsule)
                .tint(Theme.card2)
                Button {
                    Task { await fetchFeed() }
                } label: {
                    ZStack {
                        if fetching { ProgressView().tint(.white) } else { Text("Hämta podden").font(.subheadline.weight(.bold)) }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .foregroundStyle(Theme.onAccent)
                    .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                .disabled(fetching)
            }

            if let preview {
                HStack(spacing: 12) {
                    Artwork(url: preview.podcast.artworkURL, size: 64, radius: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preview.podcast.title).font(.headline).lineLimit(2)
                        Text("\(preview.podcast.author) · \(preview.episodes.count) avsnitt")
                            .font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                    }
                    Spacer()
                }
                .padding(12)
                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if catalog.contains(preview.podcast.feedURL) {
                    Text("Podden finns redan i Athena.").font(.footnote).foregroundStyle(Theme.secondary)
                } else {
                    Button {
                        Task { await add(preview.podcast) }
                    } label: {
                        Label("Lägg till i Athena", systemImage: "plus")
                            .font(.headline)
                            .foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(adding != nil)
                }
            }
        }
    }

    @ViewBuilder
    private func addButton(for p: Podcast) -> some View {
        if catalog.contains(p.feedURL) {
            Text("Tillagd")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Theme.card2, in: Capsule())
        } else {
            Button {
                Task {
                    var full = p
                    if let r = try? await FeedParser.fetch(feedURL: p.feedURL) {
                        full = r.podcast
                        if full.category == nil { full.category = p.category }
                        if full.artworkURL == nil { full.artworkURL = p.artworkURL }
                    }
                    await add(full)
                }
            } label: {
                ZStack {
                    if adding == p.feedURL { ProgressView().tint(.white) } else { Text("Lägg till").font(.footnote.weight(.bold)) }
                }
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 14)
                .frame(minWidth: 86)
                .frame(height: 36)
                .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(PressableStyle())
            .disabled(adding != nil)
        }
    }

    private func runSearch(immediately: Bool) {
        searchTask?.cancel()
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { results = nil; searching = false; return }
        searchTask = Task {
            if !immediately { try? await Task.sleep(nanoseconds: 450_000_000) }
            if Task.isCancelled { return }
            searching = true
            let found = (try? await PodcastAPI.search(term)) ?? []
            if Task.isCancelled { return }
            results = found
            searching = false
        }
    }

    private func fetchFeed() async {
        let v = rss.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { errorText = "Klistra in en länk först."; return }
        fetching = true
        defer { fetching = false }
        do {
            preview = try await FeedParser.fetch(feedURL: FeedParser.normalize(v))
        } catch {
            errorText = "Kunde inte läsa flödet. Kontrollera att länken är ett RSS-flöde."
        }
    }

    private func add(_ p: Podcast) async {
        adding = p.feedURL
        defer { adding = nil }
        do {
            try await catalog.add(p)
        } catch {
            errorText = error.localizedDescription.contains("duplicate") ? "Podden finns redan i Athena." : "Kunde inte lägga till: \(error.localizedDescription)"
        }
    }
}
