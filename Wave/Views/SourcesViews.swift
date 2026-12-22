import SwiftUI
import UniformTypeIdentifiers

// MARK: - Inställningar → Källor

/// Listan med metadatakällor eller nedladdningskällor
struct SourceListView: View {
    let kind: SourceKind
    @ObservedObject private var store = SourceStore.shared
    @State private var showAdd = false

    var body: some View {
        List {
            Section {
                ForEach(store.list(kind)) { s in
                    NavigationLink {
                        SourceDetailView(id: s.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: kind == .metadata ? "books.vertical.fill" : (s.isDebrid ? "link" : "arrow.down.circle.fill"))
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(s.enabled ? Theme.accent : Theme.secondary)
                                .frame(width: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(verbatim: s.name).foregroundStyle(.white)
                                    if s.builtIn { Tag("Inbyggd") }
                                    if s.isDebrid { Tag("Debrid") }
                                }
                                if !s.summary.isEmpty {
                                    Text(verbatim: s.summary).font(.caption).foregroundStyle(Theme.secondary).lineLimit(2)
                                }
                            }
                            Spacer(minLength: 6)
                            Toggle("", isOn: Binding(get: { s.enabled }, set: { store.setEnabled(s, $0) }))
                                .labelsHidden()
                        }
                    }
                    .swipeActions {
                        if !s.builtIn {
                            Button(role: .destructive) { store.remove(s) } label: { Label("Ta bort", systemImage: "trash") }
                        }
                    }
                }
            } footer: {
                Text(LocalizedStringKey(kind == .metadata
                     ? "Metadatakällor ger titlar, författare och omslag, och fyller Utforska under Källor i Ljudböcker."
                     : "Nedladdningskällor letar upp ljudfiler och ljudboksflöden till en bok. Samma JSON-format som i Cinder och Pageturner fungerar."))
            }
            .listRowBackground(Theme.card)
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle(I18n.t(kind.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Lägg till källa")
            }
        }
        .sheet(isPresented: $showAdd) { SourceAddView(kind: kind) }
    }
}

private struct Tag: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Theme.accent.opacity(0.18), in: Capsule())
            .foregroundStyle(Theme.accent)
    }
}

/// En källa: info, nyckel, test, JSON och ta bort
struct SourceDetailView: View {
    let id: String
    @ObservedObject private var store = SourceStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var testing = false
    @State private var testResult: String?
    @State private var showJSON = false
    @State private var updating = false

    private var item: SourceItem? { store.items.first { $0.id == id } }

    var body: some View {
        List {
            if let s = item {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: s.name).font(.title3.weight(.semibold))
                        HStack(spacing: 6) {
                            if !s.version.isEmpty { Text(verbatim: "v" + s.version).font(.caption).foregroundStyle(Theme.secondary) }
                            if s.builtIn { Tag("Inbyggd") }
                        }
                        if !s.summary.isEmpty { Text(verbatim: s.summary).font(.subheadline).foregroundStyle(Theme.secondary) }
                    }
                    .padding(.vertical, 4)
                    Toggle("Påslagen", isOn: Binding(get: { s.enabled }, set: { store.setEnabled(s, $0) }))
                }
                .listRowBackground(Theme.card)

                if s.isDebrid {
                    Section {
                        Label("Den här källan ger länkar till en debrid-tjänst. Athena kan inte spela sådana länkar än, så källan visar bara vad den hittar.", systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                    }
                    .listRowBackground(Theme.card)
                }

                if s.needsKey {
                    Section {
                        SecureField("API-nyckel", text: $key)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit { store.setKey(key, for: s) }
                        Button("Spara nyckeln") { store.setKey(key, for: s); testResult = I18n.t("Nyckeln är sparad") }
                    } header: {
                        Text("Nyckel")
                    } footer: {
                        Text("Nyckeln sparas i iPhonens nyckelring och skickas bara till den här källan.")
                    }
                    .listRowBackground(Theme.card)
                }

                Section {
                    Button {
                        testing = true
                        testResult = nil
                        Task {
                            let r = await store.test(s)
                            testing = false
                            switch r {
                            case .success(let n): testResult = I18n.t("Fungerar") + " · " + I18n.t("# träffar").replacingOccurrences(of: "#", with: "\(n)")
                            case .failure(let e): testResult = e.localizedDescription
                            }
                        }
                    } label: {
                        HStack {
                            Label("Testa källan", systemImage: "bolt.horizontal.fill")
                            Spacer()
                            if testing { ProgressView() }
                        }
                    }
                    if let t = testResult { Text(verbatim: t).font(.footnote).foregroundStyle(Theme.secondary) }
                    if let origin = s.originURL {
                        Button {
                            updating = true
                            Task {
                                do { _ = try await store.importURL(origin, kind: s.kind); testResult = I18n.t("Källan är uppdaterad") }
                                catch { testResult = error.localizedDescription }
                                updating = false
                            }
                        } label: {
                            HStack {
                                Label("Hämta senaste versionen", systemImage: "arrow.clockwise")
                                Spacer()
                                if updating { ProgressView() }
                            }
                        }
                    }
                    Button { showJSON.toggle() } label: {
                        Label(I18n.t(showJSON ? "Dölj JSON" : "Visa JSON"), systemImage: "curlybraces")
                    }
                    if showJSON {
                        Text(verbatim: s.raw)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .textSelection(.enabled)
                    }
                }
                .listRowBackground(Theme.card)

                if !s.builtIn {
                    Section {
                        Button(role: .destructive) {
                            store.remove(s)
                            dismiss()
                        } label: { Label("Ta bort källan", systemImage: "trash") }
                    }
                    .listRowBackground(Theme.card)
                }
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle(item?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if let s = item { key = store.key(for: s) ?? "" } }
    }
}

/// Lägg till en källa: från en länk, inklistrad JSON eller en fil
struct SourceAddView: View {
    let kind: SourceKind
    @ObservedObject private var store = SourceStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var mode = 0
    @State private var link = ""
    @State private var pasted = ""
    @State private var picking = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Hur", selection: $mode) {
                        Text("Länk").tag(0)
                        Text("Klistra in").tag(1)
                        Text("Fil").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }
                switch mode {
                case 0:
                    Section {
                        TextField("https://…/source.json", text: $link)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } footer: { Text("Adressen till en JSON-fil med en eller flera källor.") }
                    .listRowBackground(Theme.card)
                case 1:
                    Section {
                        TextEditor(text: $pasted)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(minHeight: 220)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Klistra in från urklipp") { pasted = UIPasteboard.general.string ?? pasted }
                    }
                    .listRowBackground(Theme.card)
                default:
                    Section {
                        Button { picking = true } label: { Label("Välj en JSON-fil", systemImage: "doc.badge.plus") }
                    } footer: { Text("Från Filer, iCloud Drive eller en fil du fått.") }
                    .listRowBackground(Theme.card)
                }
                if let error {
                    Section { Text(verbatim: error).font(.footnote).foregroundStyle(.red) }
                        .listRowBackground(Theme.card)
                }
            }
            .tint(Theme.accent)
            .scrollContentBackground(.hidden)
            .background(ScreenBackground())
            .navigationTitle("Lägg till källa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() } }
                if mode != 2 {
                    ToolbarItem(placement: .confirmationAction) {
                        if busy { ProgressView() } else {
                            Button("Lägg till") { add() }
                                .disabled(mode == 0 ? link.isEmpty : pasted.isEmpty)
                        }
                    }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.json, .plainText, .data]) { result in
                guard case .success(let url) = result else { return }
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                do {
                    let text = try String(contentsOf: url, encoding: .utf8)
                    try store.importJSON(text, kind: kind)
                    dismiss()
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
        .presentationDetents([.large])
    }

    private func add() {
        error = nil
        if mode == 1 {
            do { try store.importJSON(pasted, kind: kind); dismiss() }
            catch { self.error = error.localizedDescription }
            return
        }
        busy = true
        Task {
            do { _ = try await store.importURL(link, kind: kind); dismiss() }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - Ljudböcker → Källor: sök och bläddra i källorna

struct SourcesBrowseView: View {
    @ObservedObject private var store = SourceStore.shared
    @State private var query = ""
    @State private var results: [SourceBook] = []
    @State private var searching = false
    @State private var sections: [SourceSection] = []
    @State private var loadingSections = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                    TextField("Sök titel eller författare", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary) }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Rensa")
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 8)

                if store.enabled(.metadata).isEmpty {
                    empty("Inga metadatakällor är påslagna", "Slå på eller lägg till en under Inställningar → Källor.")
                } else if !query.isEmpty {
                    if searching && results.isEmpty {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                    } else if results.isEmpty {
                        empty("Inga träffar", "Prova en annan titel eller en annan källa.")
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14)], spacing: 18) {
                            ForEach(results) { b in bookCell(b, width: nil) }
                        }
                        .padding(16)
                    }
                } else if loadingSections && sections.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                } else {
                    ForEach(sections) { sec in
                        Text(verbatim: I18n.t(sec.title))
                            .font(.title3.weight(.bold))
                            .padding(.horizontal, 16)
                            .padding(.top, 22)
                            .padding(.bottom, 10)
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 14) {
                                ForEach(sec.books) { b in bookCell(b, width: 130) }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(ScreenBackground())
        .navigationTitle("Källor")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    NavigationLink { SourceListView(kind: .metadata) } label: { Label("Metadatakällor", systemImage: "books.vertical") }
                    NavigationLink { SourceListView(kind: .download) } label: { Label("Nedladdningskällor", systemImage: "arrow.down.circle") }
                    NavigationLink { MyTorBoxView() } label: { Label("Mina TorBox-filer", systemImage: "externaldrive.fill") }
                } label: { Image(systemName: "slider.horizontal.3") }
                .accessibilityLabel("Hantera källor")
            }
        }
        .task {
            loadingSections = true
            sections = await store.discoverSections()
            loadingSections = false
        }
        .task(id: query) {
            let q = query.trimmingCharacters(in: .whitespaces)
            guard q.count > 1 else { results = []; return }
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            searching = true
            let r = await store.searchBooks(q)
            guard !Task.isCancelled else { return }
            results = r
            searching = false
        }
    }

    private func bookCell(_ b: SourceBook, width: CGFloat?) -> some View {
        NavigationLink {
            SourceBookView(book: b)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                BookCover(url: b.cover, title: b.title)
                    .frame(width: width)
                    .frame(maxWidth: width == nil ? .infinity : nil)
                Text(verbatim: b.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(2)
                if !b.author.isEmpty { Text(verbatim: b.author).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1) }
            }
            .frame(width: width, alignment: .leading)
        }
        .buttonStyle(PressableStyle())
    }

    private func empty(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "puzzlepiece.extension").font(.system(size: 34)).foregroundStyle(Theme.secondary)
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .padding(.horizontal, 30)
    }
}

/// Bokomslag i stående format (2:3), med titeln om bilden saknas
struct BookCover: View {
    let url: String?
    let title: String

    var body: some View {
        Color.clear
            .aspectRatio(2 / 3, contentMode: .fit)
            .overlay {
                AsyncImage(url: URL(string: url ?? "")) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFill()
                    } else {
                        ZStack {
                            LinearGradient(colors: [Theme.card2, Theme.card], startPoint: .top, endPoint: .bottom)
                            Text(verbatim: title).font(.caption.weight(.semibold)).foregroundStyle(Theme.secondary)
                                .multilineTextAlignment(.center).padding(8)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// En bok från en källa: info och ljudfilerna som nedladdningskällorna hittar
struct SourceBookView: View {
    let book: SourceBook
    @EnvironmentObject var player: Player
    @EnvironmentObject var library: Library
    @ObservedObject private var store = SourceStore.shared
    @State private var files: [SourceFile] = []
    @State private var loading = true
    @State private var working: UUID?
    @State private var message: String?
    @State private var report: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    BookCover(url: book.cover, title: book.title).frame(width: 130)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: book.title).font(.title3.weight(.bold))
                        if !book.author.isEmpty { Text(verbatim: book.author).foregroundStyle(Theme.secondary) }
                        if let y = book.year { Text(verbatim: y).font(.caption).foregroundStyle(Theme.secondary) }
                        Text(verbatim: book.sourceName).font(.caption2.weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                }
                if !book.genres.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(book.genres, id: \.self) { g in
                                Text(verbatim: g).font(.caption).padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(Theme.card2, in: Capsule())
                            }
                        }
                    }
                }
                if let d = book.description, !d.isEmpty {
                    Text(verbatim: d).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(8)
                }

                Text("Ljudfiler").font(.headline).padding(.top, 8)
                if store.enabled(.download).isEmpty {
                    Text("Inga nedladdningskällor är påslagna. Lägg till en under Inställningar → Källor.")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                } else if loading {
                    HStack(spacing: 10) { ProgressView(); Text("Letar i dina källor …").foregroundStyle(Theme.secondary) }
                } else if files.isEmpty {
                    Text("Ingen av dina källor hittade boken.").font(.subheadline).foregroundStyle(Theme.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(report, id: \.self) { Text(verbatim: $0).font(.caption).foregroundStyle(Theme.secondary) }
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(files) { f in fileRow(f) }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                if let message { Text(verbatim: message).font(.footnote).foregroundStyle(Theme.secondary) }
            }
            .padding(16)
        }
        .background(ScreenBackground())
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            loading = true
            let r = await store.findFilesWithReport(for: book)
            files = r.files
            report = r.report
            loading = false
        }
    }

    @ViewBuilder private func fileRow(_ f: SourceFile) -> some View {
        let sub = [f.sourceName, f.format?.uppercased(), f.quality, f.size.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        let label = HStack(spacing: 12) {
            Image(systemName: icon(f)).font(.system(size: 18, weight: .semibold))
                .foregroundStyle(f.kind == .other || f.kind == .debrid ? Theme.secondary : Theme.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: f.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(2)
                Text(verbatim: sub).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                switch f.kind {
                case .debrid: Text("Stöds inte").font(.caption2).foregroundStyle(Theme.secondary)
                case .other: Text("Inte en ljudfil").font(.caption2).foregroundStyle(Theme.secondary)
                default: EmptyView()
                }
            }
            Spacer(minLength: 4)
            if working == f.id { ProgressView() }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())

        switch f.kind {
        case .feed:
            // Ett RSS-flöde: öppnas som en ljudbok med alla kapitel
            NavigationLink {
                PodcastView(podcast: Podcast(feedURL: f.url, title: book.title, author: book.author, artworkURL: book.cover,
                                             summary: book.description, category: nil, kind: "audiobook"))
            } label: { HStack { label; Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary).padding(.trailing, 14) } }
            .buttonStyle(PressableStyle())
        case .audio:
            HStack(spacing: 0) {
                Button { act(f, download: false) } label: { label }.buttonStyle(PressableStyle())
                Button { act(f, download: true) } label: {
                    Image(systemName: "arrow.down.circle").font(.title3).foregroundStyle(Theme.accent).frame(width: 44, height: 44)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Ladda ner")
                .padding(.trailing, 8)
            }
        default:
            label
        }
    }

    private func icon(_ f: SourceFile) -> String {
        switch f.kind {
        case .feed: return "list.bullet.rectangle.portrait.fill"
        case .audio: return "play.circle.fill"
        case .debrid: return "link"
        case .other: return "doc"
        }
    }

    /// Spelar filen eller laddar ner den (efter andra steget om källan har ett)
    private func act(_ f: SourceFile, download: Bool) {
        working = f.id
        message = nil
        Task {
            defer { working = nil }
            do {
                let url = try await SourceEngine.resolve(f)
                let e = Episode(id: url, podcastFeed: "source:" + f.sourceID, podcastTitle: book.author.isEmpty ? book.title : book.author,
                                title: f.title, summary: book.description, audioURL: url, pubDate: nil, duration: nil, artworkURL: book.cover)
                if download {
                    library.download(e)
                    message = I18n.t("Laddas ner – finns sedan under Bibliotek → Nedladdat")
                } else {
                    player.play(e)
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }
}


// MARK: - TorBox

/// Inställningar → Källor → TorBox: nyckeln och ett test
struct TorBoxSettingsView: View {
    @State private var key = TorBox.key ?? ""
    @State private var status: String?
    @State private var testing = false

    var body: some View {
        List {
            Section {
                SecureField("API-nyckel", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Spara") { save() }
                Button {
                    save()
                    testing = true
                    status = nil
                    Task {
                        do { status = I18n.t("Ansluten") + " · " + (try await TorBox.account()) }
                        catch { status = error.localizedDescription }
                        testing = false
                    }
                } label: {
                    HStack { Text("Testa anslutningen"); Spacer(); if testing { ProgressView() } }
                }
                .disabled(key.isEmpty)
                if let status { Text(verbatim: status).font(.footnote).foregroundStyle(Theme.secondary) }
            } header: {
                Text("TorBox")
            } footer: {
                Text("Athena spelar och laddar ner ljudfilerna i ditt TorBox-konto under Mina TorBox-filer. Nyckeln hittar du på torbox.app under Settings. Den sparas i iPhonens nyckelring och skickas bara till TorBox.")
            }
            .listRowBackground(Theme.card)
            if !key.isEmpty {
                Section {
                    Button(role: .destructive) { key = ""; TorBox.setKey(nil); status = nil } label: { Text("Ta bort nyckeln") }
                }
                .listRowBackground(Theme.card)
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle("TorBox")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() {
        TorBox.setKey(key)
        status = key.isEmpty ? nil : I18n.t("Nyckeln är sparad")
    }
}

/// Ljudfilerna i en debrid-länk, hämtade via TorBox: spela eller ladda ner en eller alla
struct TorBoxFilesView: View {
    /// Ett torrent-id i kontot, eller en egen länk (magnet, hash eller torrentfil) som läggs till först
    var torrentID: Int? = nil
    var link: String? = nil
    let book: SourceBook
    @EnvironmentObject var player: Player
    @EnvironmentObject var library: Library
    @State private var torrent: Int?
    @State private var files: [TorBox.File] = []
    @State private var loading = true
    @State private var error: String?
    @State private var message: String?

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    BookCover(url: book.cover, title: book.title).frame(width: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: book.title).font(.headline)
                        if !book.author.isEmpty { Text(verbatim: book.author).font(.subheadline).foregroundStyle(Theme.secondary) }
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Theme.card)

            if loading {
                Section {
                    HStack(spacing: 10) { ProgressView(); Text("Skickar till TorBox …").foregroundStyle(Theme.secondary) }
                }
                .listRowBackground(Theme.card)
            } else if let error {
                Section {
                    Text(verbatim: error).font(.subheadline).foregroundStyle(Theme.secondary)
                    Button("Försök igen") { Task { await load() } }
                }
                .listRowBackground(Theme.card)
            } else if let torrent {
                Section {
                    Button {
                        let eps = episodes(torrent)
                        guard let first = eps.first else { return }
                        player.play(first)
                        for e in eps.dropFirst() { library.enqueue(e) }
                    } label: { Label("Spela alla", systemImage: "play.fill") }
                    Button {
                        for e in episodes(torrent) { library.download(e) }
                        message = I18n.t("Laddas ner – finns sedan under Bibliotek → Nedladdat")
                    } label: { Label("Ladda ner alla", systemImage: "arrow.down.circle") }
                    if let message { Text(verbatim: message).font(.footnote).foregroundStyle(Theme.secondary) }
                }
                .listRowBackground(Theme.card)
                Section(I18n.t("# filer").replacingOccurrences(of: "#", with: "\(files.count)")) {
                    ForEach(Array(episodes(torrent).enumerated()), id: \.offset) { i, e in
                        HStack(spacing: 12) {
                            Button { player.play(e) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(Theme.accent)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: e.title).font(.subheadline).foregroundStyle(.white).lineLimit(2)
                                        Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(files[i].size), countStyle: .file))
                                            .font(.caption).foregroundStyle(Theme.secondary)
                                    }
                                    Spacer(minLength: 4)
                                }
                            }
                            .buttonStyle(PressableStyle())
                            Button { library.download(e) } label: {
                                Image(systemName: library.isDownloaded(e) ? "checkmark.circle.fill" : "arrow.down.circle")
                                    .font(.title3).foregroundStyle(Theme.accent)
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Ladda ner")
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle("TorBox")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let r = try await TorBox.audioFiles(torrentID: torrentID, link: link, name: book.title)
            torrent = r.torrent
            files = r.files
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    /// Ett avsnitt per fil, i ordning (som kapitel i en ljudbok)
    private func episodes(_ torrent: Int) -> [Episode] {
        files.map { f in
            Episode(id: "torbox:\(torrent):\(f.id)", podcastFeed: "torbox:\(torrent)",
                    podcastTitle: book.author.isEmpty ? book.title : book.author,
                    title: files.count == 1 ? book.title : (f.shortName as NSString).deletingPathExtension,
                    summary: book.description, audioURL: TorBox.streamURL(torrent: torrent, file: f.id),
                    pubDate: nil, duration: nil, artworkURL: book.cover)
        }
    }
}


/// Mina TorBox-filer: det som finns i ditt TorBox-konto, och egna magnetlänkar eller torrentfiler
struct MyTorBoxView: View {
    @State private var items: [TorBox.Item] = []
    @State private var loading = true
    @State private var error: String?
    @State private var adding = false

    var body: some View {
        List {
            if TorBox.key == nil {
                Section {
                    Text("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox").foregroundStyle(Theme.secondary)
                    NavigationLink { TorBoxSettingsView() } label: { Label("TorBox", systemImage: "key.fill") }
                }
                .listRowBackground(Theme.card)
            } else if loading && items.isEmpty {
                Section { HStack(spacing: 10) { ProgressView(); Text("Hämtar dina filer …").foregroundStyle(Theme.secondary) } }
                    .listRowBackground(Theme.card)
            } else if let error {
                Section { Text(verbatim: error).foregroundStyle(Theme.secondary) }.listRowBackground(Theme.card)
            } else if items.isEmpty {
                Section { Text("Ditt TorBox-konto är tomt. Lägg till en egen magnetlänk eller torrentfil med plus-knappen.").foregroundStyle(Theme.secondary) }
                    .listRowBackground(Theme.card)
            } else {
                Section {
                    ForEach(items) { t in
                        NavigationLink {
                            TorBoxFilesView(torrentID: t.id, book: SourceBook(title: t.name, author: "", sourceName: "TorBox"))
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(verbatim: t.name).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(2)
                                Text(verbatim: [ByteCountFormatter.string(fromByteCount: Int64(t.size), countStyle: .file),
                                                t.ready ? I18n.t("Klar") : I18n.t("Hämtas # %").replacingOccurrences(of: "#", with: "\(Int(t.progress * 100))")]
                                    .joined(separator: " · "))
                                    .font(.caption).foregroundStyle(t.ready ? Theme.secondary : Theme.accent)
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle("Mina TorBox-filer")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if TorBox.key != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Lägg till")
                }
            }
        }
        .refreshable { await load() }
        .task { await load() }
        .sheet(isPresented: $adding, onDismiss: { Task { await load() } }) { TorBoxAddView() }
    }

    private func load() async {
        guard TorBox.key != nil else { loading = false; return }
        loading = true
        do { items = try await TorBox.myList(); error = nil }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

/// Lägg till en egen magnetlänk eller torrentfil i TorBox
struct TorBoxAddView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var picking = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("magnet:?xt=urn:btih:…", text: $link, axis: .vertical)
                        .lineLimit(1...4)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Klistra in från urklipp") { link = UIPasteboard.general.string ?? link }
                    Button { picking = true } label: { Label("Välj en torrentfil", systemImage: "doc.badge.plus") }
                } footer: {
                    Text("Bara sådant du själv äger eller har rätt att dela. Filen läggs i ditt TorBox-konto och syns sedan under Mina TorBox-filer.")
                }
                .listRowBackground(Theme.card)
                if let error { Section { Text(verbatim: error).foregroundStyle(.red).font(.footnote) }.listRowBackground(Theme.card) }
            }
            .tint(Theme.accent)
            .scrollContentBackground(.hidden)
            .background(ScreenBackground())
            .navigationTitle("Lägg till i TorBox")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if busy { ProgressView() } else {
                        Button("Lägg till") { add { try await TorBox.add(link: link, name: "") } }.disabled(link.isEmpty)
                    }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [UTType(filenameExtension: "torrent") ?? .data, .data]) { result in
                guard case .success(let url) = result else { return }
                let ok = url.startAccessingSecurityScopedResource()
                let data = try? Data(contentsOf: url)
                if ok { url.stopAccessingSecurityScopedResource() }
                guard let data else { return }
                add { try await TorBox.add(torrentFile: data, name: url.deletingPathExtension().lastPathComponent) }
            }
        }
    }

    private func add(_ work: @escaping () async throws -> Int) {
        busy = true
        error = nil
        Task {
            do { _ = try await work(); dismiss() }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}
