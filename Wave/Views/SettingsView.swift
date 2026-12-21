import SwiftUI
import AVKit
import UniformTypeIdentifiers

/// Rund profilbild med initial (eller en figur om inget namn finns)
struct ProfileAvatar: View {
    let name: String
    var size: CGFloat = 40
    var busy = false

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Theme.deep, Theme.accent2],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            if let first = name.trimmingCharacters(in: .whitespaces).first {
                Text(String(first).uppercased())
                    .font(.system(size: size * 0.42, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if busy {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: size * 0.3, height: size * 0.3)
                    .overlay(Circle().stroke(Theme.bg, lineWidth: 2))
            }
        }
    }
}

/// AirPlay-knapp (systemets egen)
struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.tintColor = .white
        v.activeTintColor = UIColor(Theme.accent)
        v.prioritizesVideoDevices = false
        return v
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

/// Inställningarna, som öppnas i helskärm från kugghjulet på Hem
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AppSettingsView(onReset: { dismiss() })
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").fontWeight(.semibold)
                        }
                        .accessibilityLabel("Tillbaka")
                    }
                }
        }
    }
}

/// Inställningar: uppspelning, nedladdningar, bibliotek, admin, data och Om Athena
struct AppSettingsView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @EnvironmentObject var catalog: CatalogService
    /// Stänger hela profilen (efter att appen återställts)
    var onReset: () -> Void = {}

    @AppStorage("skipBack") private var skipBack = 15
    @AppStorage("skipForward") private var skipForward = 30
    @AppStorage("autoNext") private var autoNext = true
    @AppStorage("autoDownload") private var autoDownload = false
    @AppStorage("deleteAfterPlay") private var deleteAfterPlay = false
    @AppStorage("notifyNew") private var notifyNew = true
    @AppStorage("lang") private var lang = "sv"

    @State private var showLogin = false
    @State private var showAdmin = false
    @State private var confirmClear = false
    @State private var confirmReset = false
    @State private var message: String?
    @AppStorage("userName") private var userName = ""

    var body: some View {
        List {
                // Profilkort som i Apple: bild, namn och statistik
                Section {
                    HStack(spacing: 14) {
                        ProfileAvatar(name: userName, size: 58)
                        VStack(alignment: .leading, spacing: 2) {
                            TextField("Ditt namn", text: $userName)
                                .font(.title3.weight(.semibold))
                                .textInputAutocapitalization(.words)
                                .submitLabel(.done)
                            Text("Tryck på namnet för att ändra")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                    HStack(spacing: 0) {
                        StatColumn(value: library.listenedLabel, label: "lyssnat")
                        Divider().frame(height: 30).overlay(Color.white.opacity(0.1))
                        StatColumn(value: "\(library.finishedCount)", label: "avsnitt klara")
                        Divider().frame(height: 30).overlay(Color.white.opacity(0.1))
                        StatColumn(value: "\(library.subscriptions.filter { !$0.isAudiobook }.count)", label: "poddar")
                        Divider().frame(height: 30).overlay(Color.white.opacity(0.1))
                        StatColumn(value: "\(library.subscriptions.filter(\.isAudiobook).count)", label: "ljudböcker")
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)

                // Grupperat som i iPhones Inställningar: tryck på en grupp för att se den
                Section {
                    group("Uppspelning", icon: "play.fill", color: .orange) {
                Section("Uppspelning") {
                    LabeledContent("Hoppa bakåt") {
                        Picker("Hoppa bakåt", selection: $skipBack) {
                            ForEach([10, 15, 30], id: \.self) { Text("\($0) s").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }
                    LabeledContent("Hoppa framåt") {
                        Picker("Hoppa framåt", selection: $skipForward) {
                            ForEach([15, 30, 45, 60], id: \.self) { Text("\($0) s").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }
                    LabeledContent("Hastighet") {
                        Picker("Hastighet", selection: Binding(
                            get: { (Double(player.rate) * 100).rounded() / 100 },
                            set: { player.setRate(Float($0)) }
                        )) {
                            ForEach([0.8, 1.0, 1.2, 1.5, 2.0], id: \.self) { r in
                                Text(String(format: "%g×", r).replacingOccurrences(of: ".", with: ",")).tag(r)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }
                    Toggle(isOn: $autoNext) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Spela nästa i kön automatiskt")
                            Text("När ett avsnitt tar slut").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                    Toggle(isOn: $player.skipSilence) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Hoppa över tystnad")
                            Text("Pauser spelas snabbare").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                    Toggle(isOn: $player.voiceBoost) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Röstförstärkning")
                            Text("Tydligare röster och jämnare ljud").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                }
                .listRowBackground(Theme.card)

                    }
                    group("Nedladdningar", icon: "arrow.down", color: .blue) {
                Section("Nedladdningar") {
                    Toggle(isOn: $autoDownload) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Ladda ner nya avsnitt automatiskt")
                            Text("Senaste avsnittet i poddarna du följer").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                    Toggle(isOn: $deleteAfterPlay) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Ta bort när avsnittet är spelat")
                            Text("Sparar utrymme på telefonen").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                }
                .listRowBackground(Theme.card)

                    }
                    group("Språk", icon: "globe", color: .teal, value: ["sv": "Svenska", "fi": "Suomi", "en": "English"][lang]) {
                Section {
                    Picker("Språk", selection: $lang) {
                        Text(verbatim: "Svenska").tag("sv")
                        Text(verbatim: "Suomi").tag("fi")
                        Text(verbatim: "English").tag("en")
                    }
                    .pickerStyle(.segmented)
                } header: { Text("Språk") }
                .listRowBackground(Theme.card)

                    }
                    group("Notiser", icon: "bell.fill", color: .red) {
                Section {
                    Toggle(isOn: $notifyNew) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nya avsnitt")
                            Text("Säger till när poddar och ljudböcker du följer får nya avsnitt")
                                .font(.caption).foregroundStyle(Theme.secondary)
                        }
                    }
                    .tint(Theme.accent)
                    .onChange(of: notifyNew) { _, on in
                        Task {
                            if on { await NewEpisodes.requestPermission() }
                            NewEpisodes.schedule()
                        }
                    }
                } header: { Text("Notiser") }
                .listRowBackground(Theme.card)

                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    group("Bibliotek", icon: "books.vertical.fill", color: .indigo) {
                Section("Bibliotek") {
                    Button {
                        Task {
                            await library.refreshAll()
                            message = "Alla poddar uppdaterade"
                        }
                    } label: {
                        HStack {
                            Label("Uppdatera alla poddar", systemImage: "arrow.clockwise")
                            Spacer()
                            if library.isRefreshing { ProgressView() }
                        }
                    }
                    if !library.subscriptions.isEmpty {
                        ShareLink(item: OPMLDocument(xml: library.opmlString()),
                                  preview: SharePreview("Athena-poddar.opml")) {
                            HStack {
                                Label("Exportera mina poddar", systemImage: "square.and.arrow.up")
                                Spacer()
                                Text("OPML").foregroundStyle(Theme.secondary)
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)

                    }
                    group("Data", icon: "externaldrive.fill", color: .gray) {
                Section("Data") {
                    Button {
                        confirmClear = true
                    } label: {
                        Label("Rensa lyssningshistorik", systemImage: "clock.arrow.circlepath")
                    }
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Återställ appen", systemImage: "trash")
                    }
                }
                .listRowBackground(Theme.card)
                .confirmationDialog("Rensa lyssningshistoriken?", isPresented: $confirmClear, titleVisibility: .visible) {
                    Button("Rensa", role: .destructive) {
                        library.clearHistory()
                        library.clearHistoryList()
                        message = "Historiken rensad"
                    }
                } message: {
                    Text("Var du slutade och vad du har spelat tas bort. Det går inte att ångra.")
                }
                .confirmationDialog("Återställa appen?", isPresented: $confirmReset, titleVisibility: .visible) {
                    Button("Återställ", role: .destructive) {
                        player.stopAndClear()
                        library.resetAll()
                        catalog.logout()
                        UserDefaults.standard.set(false, forKey: "onboarded")
                        onReset()
                    }
                } message: {
                    Text("Alla poddar, nedladdningar och inställningar tas bort. Det går inte att ångra.")
                }

                    }
                }
                .listRowBackground(Theme.card)

                Section("Admin") {
                    // En knapp: inloggad → adminpanelen direkt, annars inloggningen (utloggning finns i adminpanelen)
                    Button {
                        if catalog.isAdmin { showAdmin = true }
                        else if catalog.hasBackend { showLogin = true }
                        else { message = "Appen är inte kopplad till databasen än." }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                            Text("Admin").foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary)
                        }
                    }
                }
                .listRowBackground(Theme.card)


                Section {
                    group("Utseende", icon: "paintbrush.fill", color: .purple) {
                        Section(I18n.t("Tema")) { ThemePicker() }
                        Section(I18n.t("Accentfärg")) { AccentPicker() }
                        Section(I18n.t("Appikon")) { AppIconPicker() }
                    }
                    group("Om appen", icon: "info.circle.fill", color: Theme.accent) {
                Section("Om appen") {
                    NavigationLink {
                        AboutView()
                    } label: {
                        Label("Om Athena", systemImage: "info.circle")
                    }
                    NavigationLink {
                        InfoPage(title: "Integritetspolicy", sections: AppInfo.privacy)
                    } label: {
                        Label("Integritetspolicy", systemImage: "hand.raised")
                    }
                    NavigationLink {
                        InfoPage(title: "Användarvillkor", sections: AppInfo.terms)
                    } label: {
                        Label("Användarvillkor", systemImage: "doc.text")
                    }
                    NavigationLink {
                        InfoPage(title: "Kontakt och support", sections: AppInfo.contact, copyText: AppInfo.contactAddress)
                    } label: {
                        Label("Kontakt och support", systemImage: "envelope")
                    }
                    LabeledContent("Version", value: AboutView.version)
                }
                .listRowBackground(Theme.card)
                    }
                }
                .listRowBackground(Theme.card)
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle("Inställningar")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: skipBack) { _, _ in player.applySkipIntervals() }
        .onChange(of: skipForward) { _, _ in player.applySkipIntervals() }
        .fullScreenCover(isPresented: $showLogin) {
            AdminLoginView(onSuccess: {
                // Efter inloggningen öppnas adminpanelen direkt
                Task {
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    showAdmin = true
                }
            })
                .environmentObject(catalog).preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $showAdmin) {
            AdminView().environmentObject(catalog).environmentObject(library).preferredColorScheme(.dark)
        }
        .alert(I18n.t(message ?? ""), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}

extension AppSettingsView {
    /// En rad med färgad ikon som öppnar en egen sida med gruppens inställningar
    @ViewBuilder
    func group<Content: View>(_ title: LocalizedStringKey, icon: String, color: Color, value: String? = nil,
                              @ViewBuilder content: @escaping () -> Content) -> some View {
        NavigationLink {
            List { content() }
                .tint(Theme.accent)
                .scrollContentBackground(.hidden)
                .background(ScreenBackground())
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .alert(I18n.t(message ?? ""), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("OK", role: .cancel) {}
                }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                Text(title)
                Spacer()
                if let value { Text(verbatim: value).foregroundStyle(Theme.secondary) }
            }
        }
    }
}

/// Om Athena: allt om appen, version, integritet, villkor och kontakt – inget öppnas i webbläsaren
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    static var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image("Mark").resizable().scaledToFit()
                        .frame(width: 72, height: 72)
                        .accessibilityHidden(true)
                    Text("Athena").font(.title.weight(.heavy))
                    Text("The home of voices").font(.subheadline).italic().foregroundStyle(Theme.accent)
                    Text("Version \(Self.version)").font(.footnote).foregroundStyle(Theme.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .listRowBackground(Color.clear)
            }

            ForEach(Array(AppInfo.about.enumerated()), id: \.offset) { _, sec in
                Section(I18n.t(sec.0)) {
                    Tx(sec.1).font(.subheadline)
                }
                .listRowBackground(Theme.card)
            }

            Section("Mer") {
                NavigationLink {
                    InfoPage(title: "Integritetspolicy", sections: AppInfo.privacy)
                } label: {
                    Label("Integritetspolicy", systemImage: "hand.raised")
                }
                NavigationLink {
                    InfoPage(title: "Användarvillkor", sections: AppInfo.terms)
                } label: {
                    Label("Användarvillkor", systemImage: "doc.text")
                }
                NavigationLink {
                    InfoPage(title: "Kontakt och support", sections: AppInfo.contact, copyText: AppInfo.contactAddress)
                } label: {
                    Label("Kontakt och support", systemImage: "envelope")
                }
            }
            .listRowBackground(Theme.card)

            Section {
                Text("© 2026 Athena")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle("Om Athena")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: { Image(systemName: "chevron.left").fontWeight(.semibold) }
                    .accessibilityLabel("Tillbaka")
            }
        }
    }
}

struct StatColumn: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Tx(value).font(.headline).foregroundStyle(Theme.accent2).lineLimit(1).minimumScaleFactor(0.7)
            Tx(label).font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct StatBox: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Tx(value).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            Tx(label).font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Välj appikon: fyra varianter av ugglan
struct AppIconPicker: View {
    @State private var current = UIApplication.shared.alternateIconName
    @State private var error: String?

    private let icons: [(name: String?, preview: String, title: String)] = [
        (nil, "PreviewClassic", "Klassisk"),
        ("AppIconMidnight", "PreviewMidnight", "Midnatt"),
        ("AppIconLight", "PreviewLight", "Ljus"),
        ("AppIconGold", "PreviewGold", "Guld"),
        ("AppIconMono", "PreviewMono", "Svartvit"),
        ("AppIconChristmas", "PreviewChristmas", "Jul"),
        ("AppIconNewYear", "PreviewNewYear", "Nyår"),
    ]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 18) {
            ForEach(icons, id: \.preview) { icon in
                let on = current == icon.name
                Button {
                    guard !on else { return }
                    UIApplication.shared.setAlternateIconName(icon.name) { err in
                        Task { @MainActor in
                            if let err { error = err.localizedDescription } else { current = icon.name }
                        }
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(icon.preview)
                            .resizable()
                            .frame(width: 78, height: 78)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(on ? Theme.accent : Color.white.opacity(0.12), lineWidth: on ? 3 : 1)
                            }
                            .scaleEffect(on ? 1.04 : 1)
                        HStack(spacing: 4) {
                            if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
                            Tx(icon.title).font(.subheadline.weight(on ? .semibold : .regular))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: on)
                }
                .buttonStyle(PressableStyle())
                .sensoryFeedback(.selection, trigger: on)
            }
        }
        .padding(.vertical, 10)
        .listRowBackground(Color.clear)
        .alert(I18n.t("Kunde inte byta ikon"), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }
}

/// Välj tema: Athena (midnattsblått), Svart (OLED) eller Dynamiskt (färg från omslaget som spelas)
struct ThemePicker: View {
    @AppStorage("appTheme") private var theme = "athena"

    var body: some View {
        HStack(spacing: 12) {
            ForEach(AppTheme.allCases, id: \.rawValue) { t in
                let on = theme == t.rawValue
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) { theme = t.rawValue }
                } label: {
                    VStack(spacing: 8) {
                        swatch(t)
                            .frame(height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(on ? Theme.accent : Color.white.opacity(0.12), lineWidth: on ? 3 : 1)
                            }
                        Tx(t.title).font(.footnote.weight(on ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PressableStyle())
                .sensoryFeedback(.selection, trigger: on)
            }
        }
        .padding(.vertical, 8)
        .listRowBackground(Color.clear)
    }

    /// Liten förhandsvisning av temat: bakgrund, ett kort och en guldrad
    @ViewBuilder private func swatch(_ t: AppTheme) -> some View {
        ZStack(alignment: .bottomLeading) {
            switch t {
            case .athena:
                LinearGradient(colors: [Color(red: 0.10, green: 0.20, blue: 0.46), Color(red: 0.02, green: 0.035, blue: 0.086)], startPoint: .top, endPoint: .bottom)
            case .oled:
                Color.black
            case .dynamic:
                LinearGradient(colors: [.purple, .orange.opacity(0.7), Color(red: 0.02, green: 0.035, blue: 0.086)], startPoint: .topLeading, endPoint: .bottom)
            }
            VStack(alignment: .leading, spacing: 4) {
                RoundedRectangle(cornerRadius: 3).fill(Theme.accent).frame(width: 34, height: 6)
                RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.35)).frame(width: 50, height: 5)
                RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.2)).frame(width: 40, height: 5)
            }
            .padding(10)
        }
    }
}

/// Välj accentfärg: knappar, markeringar och detaljer i hela appen
struct AccentPicker: View {
    @AppStorage("accent") private var accent = "gold"

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 14) {
            ForEach(AccentChoice.allCases, id: \.rawValue) { c in
                let on = accent == c.rawValue
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { accent = c.rawValue }
                } label: {
                    VStack(spacing: 6) {
                        Circle()
                            .fill(LinearGradient(colors: [c.light, c.color, c.dark], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 40, height: 40)
                            .overlay {
                                if on { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.onAccent) }
                            }
                            .overlay { Circle().strokeBorder(Color.white.opacity(on ? 0.9 : 0.12), lineWidth: on ? 2.5 : 1).padding(-4) }
                        Tx(c.title).font(.caption2.weight(on ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PressableStyle())
                .sensoryFeedback(.selection, trigger: on)
            }
        }
        .padding(.vertical, 10)
        .listRowBackground(Color.clear)
    }
}
