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

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.activeTintColor = UIColor(Theme.accent)
    }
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
                        Section {
                            appearanceLink("Tema", icon: "circle.lefthalf.filled") { ThemePicker() }
                            appearanceLink("Accentfärg", icon: "paintpalette.fill") { AccentPicker() }
                            appearanceLink("Appikon", icon: "app.badge.fill") { AppIconPicker() }
                            appearanceLink("Menyrad", icon: "dock.rectangle") { DockPicker() }
                            appearanceLink("Spelare", icon: "play.rectangle.fill") { PlayerStylePicker() }
                            appearanceLink("Tidslinje", icon: "waveform.path") { ScrubberPicker() }
                        }
                        .listRowBackground(Theme.card)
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
    /// En knapp under Utseende som öppnar en egen sida med en väljare
    func appearanceLink<Content: View>(_ title: String, icon: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        NavigationLink {
            List { Section { content() }.listRowBackground(Theme.card) }
                .tint(Theme.accent)
                .scrollContentBackground(.hidden)
                .background(ScreenBackground())
                .navigationTitle(I18n.t(title))
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                Tx(title)
            }
        }
    }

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
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 12)], spacing: 14) {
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
            case .christmas:
                ZStack {
                    LinearGradient(colors: [Color(red: 0.55, green: 0.08, blue: 0.12), t.colors.bg], startPoint: .topLeading, endPoint: .bottom)
                    RadialGradient(colors: [Color(red: 0.10, green: 0.55, blue: 0.30).opacity(0.6), .clear], center: .topTrailing, startRadius: 2, endRadius: 70)
                    ForEach(0..<9, id: \.self) { i in
                        Circle().fill(.white.opacity(0.7)).frame(width: 2.5, height: 2.5)
                            .offset(x: CGFloat([-30, -12, 8, 26, -22, 14, 32, -4, 20][i]), y: CGFloat([-36, -24, -38, -20, -6, -10, 2, 10, -30][i]))
                    }
                }
            case .newyear:
                ZStack {
                    LinearGradient(colors: [Color(red: 0.35, green: 0.22, blue: 0.62), t.colors.bg], startPoint: .top, endPoint: .bottom)
                    RadialGradient(colors: [Color(red: 0.95, green: 0.78, blue: 0.40).opacity(0.55), .clear], center: .top, startRadius: 2, endRadius: 60)
                    ForEach(0..<7, id: \.self) { i in
                        Image(systemName: "sparkle").font(.system(size: CGFloat([7, 5, 9, 6, 5, 8, 6][i])))
                            .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.62))
                            .offset(x: CGFloat([-28, -8, 18, 32, -18, 6, 26][i]), y: CGFloat([-34, -24, -36, -16, -10, -4, -2][i]))
                    }
                }
            case .goldenhour:
                LinearGradient(colors: [Color(red: 1.0, green: 0.66, blue: 0.30), Color(red: 0.90, green: 0.35, blue: 0.45), t.colors.bg], startPoint: .top, endPoint: .bottom)
            case .aurora:
                ZStack {
                    t.colors.bg
                    Ellipse().fill(Color(red: 0.20, green: 0.95, blue: 0.55).opacity(0.7)).frame(width: 110, height: 30).rotationEffect(.degrees(-15)).offset(y: -26).blur(radius: 12)
                    Ellipse().fill(Color(red: 0.10, green: 0.70, blue: 0.85).opacity(0.6)).frame(width: 90, height: 24).rotationEffect(.degrees(10)).offset(x: 10, y: -8).blur(radius: 12)
                }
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


/// Välj hur menyn längst ner ser ut: fyra små förhandsvisningar
struct DockPicker: View {
    @AppStorage("dockStyle") private var dock = "ios26"

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 16) {
            ForEach(DockStyle.allCases, id: \.rawValue) { d in
                let on = dock == d.rawValue
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { dock = d.rawValue }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        DockPreview(style: d)
                            .frame(height: 150)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(on ? Theme.accent : Color.white.opacity(0.12), lineWidth: on ? 3 : 1)
                            }
                        HStack(spacing: 4) {
                            if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
                            Tx(d.title).font(.subheadline.weight(on ? .semibold : .regular))
                        }
                        Tx(d.subtitle).font(.caption2).foregroundStyle(Theme.secondary).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(PressableStyle())
                .sensoryFeedback(.selection, trigger: on)
            }
        }
        .padding(.vertical, 10)
        .listRowBackground(Color.clear)
    }
}

/// Liten ritad bild av en menystil (nederkanten av en telefon)
struct DockPreview: View {
    let style: DockStyle
    private let icons = ["house.fill", "mic.fill", "book.fill", "books.vertical.fill"]

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.bg
            VStack(alignment: .leading, spacing: 6) {
                ForEach(0..<6, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.08))
                        .frame(width: [110, 80, 60, 110, 90, 70][i], height: 8)
                }
                Spacer()
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            dock
        }
    }

    @ViewBuilder private var dock: some View {
        switch style {
        case .ios26:
            VStack(spacing: 5) {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3).fill(Theme.accent).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.5)).frame(width: 40, height: 4)
                    Spacer()
                    Image(systemName: "play.fill").font(.system(size: 8))
                }
                .padding(.horizontal, 8).frame(height: 22)
                .background(.ultraThinMaterial, in: Capsule())
                iconRow(size: 10, labels: false)
                    .frame(height: 24)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(6)
        case .spotify:
            VStack(spacing: 4) {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(Theme.accent).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.6)).frame(width: 40, height: 4)
                    Spacer()
                    Image(systemName: "play.fill").font(.system(size: 8))
                }
                .padding(.horizontal, 6).frame(height: 22)
                .background(Color(red: 0.36, green: 0.23, blue: 0.18), in: RoundedRectangle(cornerRadius: 5))
                .padding(.horizontal, 4)
                iconRow(size: 10, labels: true).padding(.bottom, 4)
            }
            .padding(.top, 30)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.75), .black], startPoint: .top, endPoint: .bottom))
        case .compact:
            HStack(spacing: 9) {
                ForEach(icons, id: \.self) { i in
                    Image(systemName: i).font(.system(size: 9)).foregroundStyle(i == icons[0] ? Theme.accent : .white.opacity(0.55))
                }
                Circle().fill(Theme.accent).frame(width: 18, height: 18)
                    .overlay { Image(systemName: "play.fill").font(.system(size: 7)).foregroundStyle(Theme.onAccent) }
            }
            .padding(.leading, 10).padding(.trailing, 3).frame(height: 24)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, 8)
        case .classic:
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(Theme.accent).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.6)).frame(width: 40, height: 4)
                    Spacer()
                    Image(systemName: "play.fill").font(.system(size: 8))
                }
                .padding(.horizontal, 6).frame(height: 22)
                .background(Theme.card2)
                Rectangle().fill(Color.white.opacity(0.1)).frame(height: 0.5)
                iconRow(size: 10, labels: true).padding(.vertical, 3).background(Theme.card)
            }
        }
    }

    private func iconRow(size: CGFloat, labels: Bool) -> some View {
        HStack {
            ForEach(icons, id: \.self) { i in
                VStack(spacing: 2) {
                    Image(systemName: i).font(.system(size: size))
                    if labels { RoundedRectangle(cornerRadius: 1).frame(width: 14, height: 2.5) }
                }
                .foregroundStyle(i == icons[0] ? (style == .spotify ? Color.white : Theme.accent) : Color.white.opacity(0.5))
                .frame(maxWidth: .infinity)
            }
        }
    }
}


/// Välj hur tidslinjen i spelaren ser ut, med en levande förhandsvisning av varje stil
struct ScrubberPicker: View {
    @AppStorage("scrubberStyle") private var style = "line"

    var body: some View {
        ForEach(ScrubberStyle.allCases, id: \.rawValue) { s in
            let on = style == s.rawValue
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { style = s.rawValue }
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Tx(s.title).foregroundStyle(.white)
                        Spacer()
                        if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
                    }
                    ScrubberTrack(style: s, fraction: 0.42, playing: true).frame(height: 24)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .sensoryFeedback(.selection, trigger: on)
        }
    }
}


/// Välj spelarens stil: Athena, Apple Music eller Spotify, med en liten ritad bild av var och en
struct PlayerStylePicker: View {
    @AppStorage("playerStyle") private var style = "athena"
    private let styles = [("athena", "Athena", "Som spelaren alltid sett ut"),
                          ("apple", "Apple Music", "Suddigt omslag, omslaget krymper vid paus"),
                          ("spotify", "Spotify", "Färg som tonar mot svart, vit spelknapp"),
                          ("cover", "Omslag", "Omslaget fyller skärmen och tonar ut suddigt")]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 16) {
            ForEach(styles, id: \.0) { k, title, sub in
                let on = style == k
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { style = k }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        PlayerPreview(style: k)
                            .aspectRatio(0.5, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(on ? Theme.accent : Color.white.opacity(0.12), lineWidth: on ? 3 : 1)
                            }
                        HStack(spacing: 4) {
                            if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
                            Tx(title).font(.caption.weight(on ? .bold : .regular)).foregroundStyle(.white).lineLimit(1)
                        }
                        Tx(sub).font(.caption2).foregroundStyle(Theme.secondary).lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(PressableStyle())
                .sensoryFeedback(.selection, trigger: on)
            }
        }
        .padding(.vertical, 10)
        .listRowBackground(Color.clear)
    }
}

/// Liten ritad bild av en spelarstil
struct PlayerPreview: View {
    let style: String
    private let art = LinearGradient(colors: [Color(red: 0.85, green: 0.45, blue: 0.3), Color(red: 0.45, green: 0.15, blue: 0.35)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                switch style {
                case "spotify":
                    LinearGradient(colors: [Color(red: 0.6, green: 0.25, blue: 0.3), Color(red: 0.07, green: 0.07, blue: 0.07)], startPoint: .top, endPoint: .bottom)
                case "apple", "cover":
                    art.blur(radius: 18).opacity(0.9)
                default:
                    LinearGradient(colors: [Color(red: 0.35, green: 0.2, blue: 0.3), .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                }
                if style == "cover" {
                    // Omslaget fyller överdelen och tonar ut
                    VStack {
                        Rectangle().fill(art)
                            .frame(height: g.size.height * 0.6)
                            .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                        Spacer()
                    }
                }
                VStack(spacing: 0) {
                    if style == "cover" {
                        HStack { Circle().fill(.white.opacity(0.3)).frame(width: 9, height: 9); Spacer(); Circle().fill(.white.opacity(0.3)).frame(width: 9, height: 9) }
                            .padding(.horizontal, 7).padding(.top, 7)
                    } else if style == "apple" {
                        Capsule().fill(.white.opacity(0.5)).frame(width: w * 0.16, height: 2.5).padding(.top, 6)
                    } else {
                        HStack {
                            Image(systemName: "chevron.down").font(.system(size: 7, weight: .bold))
                            Spacer()
                            RoundedRectangle(cornerRadius: 1).fill(.white.opacity(0.6)).frame(width: w * 0.3, height: 3)
                            Spacer()
                            Circle().fill(.white.opacity(0.6)).frame(width: 4, height: 4)
                        }
                        .padding(.horizontal, 7).padding(.top, 7)
                    }
                    Spacer(minLength: 4)
                    if style != "cover" {
                    RoundedRectangle(cornerRadius: style == "spotify" ? 3 : 6).fill(art)
                        .frame(width: w * (style == "apple" ? 0.66 : 0.78), height: w * (style == "apple" ? 0.66 : 0.78))
                        .shadow(color: .black.opacity(0.4), radius: 5, y: 3)
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 1).fill(.white).frame(width: w * 0.5, height: 4)
                        RoundedRectangle(cornerRadius: 1).fill(.white.opacity(0.5)).frame(width: w * 0.35, height: 3)
                        Capsule().fill(.white.opacity(0.3)).frame(height: 2)
                            .overlay(alignment: .leading) { Capsule().fill(.white).frame(width: w * 0.3, height: 2) }
                            .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 9)
                    HStack(spacing: w * 0.1) {
                        Image(systemName: "gobackward.15").font(.system(size: 8, weight: .semibold))
                        if style == "spotify" || style == "cover" {
                            Circle().fill(.white).frame(width: 18, height: 18)
                                .overlay { Image(systemName: "play.fill").font(.system(size: 8)).foregroundStyle(.black) }
                        } else {
                            Image(systemName: "play.fill").font(.system(size: 14))
                        }
                        Image(systemName: "goforward.30").font(.system(size: 8, weight: .semibold))
                    }
                    .padding(.vertical, 8)
                    Spacer(minLength: 2)
                }
                .foregroundStyle(.white)
            }
        }
    }
}
