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

struct SettingsView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var player: Player
    @Environment(\.dismiss) private var dismiss

    @AppStorage("userName") private var userName = ""
    @AppStorage("skipBack") private var skipBack = 15
    @AppStorage("skipForward") private var skipForward = 30
    @AppStorage("autoNext") private var autoNext = true
    @AppStorage("autoDownload") private var autoDownload = false
    @AppStorage("deleteAfterPlay") private var deleteAfterPlay = false

    @EnvironmentObject var catalog: CatalogService
    @State private var showLogin = false
    @State private var showAdmin = false
    @State private var confirmClear = false
    @State private var confirmReset = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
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
                        StatColumn(value: "\(library.subscriptions.count)", label: "poddar")
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)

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
                }
                .listRowBackground(Theme.card)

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

                Section("Admin") {
                    if catalog.isAdmin {
                        Button {
                            showAdmin = true
                        } label: {
                            HStack {
                                Label("Hantera poddar", systemImage: "checkmark.shield")
                                Spacer()
                                Text("\(catalog.podcasts.count) poddar").foregroundStyle(Theme.secondary)
                            }
                        }
                        Button {
                            catalog.logout()
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Label("Logga ut", systemImage: "rectangle.portrait.and.arrow.right")
                                Text(catalog.adminEmail).font(.footnote).foregroundStyle(Theme.secondary)
                            }
                        }
                    } else {
                        Button {
                            if catalog.hasBackend { showLogin = true } else { message = "Appen är inte kopplad till databasen än." }
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Label("Logga in som admin", systemImage: "checkmark.shield")
                                Text("Bara för den som sköter poddarna i Athena").font(.footnote).foregroundStyle(Theme.secondary)
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)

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

                Section {
                    Text("Athena 1.0\nDet du följer och lyssnar på sparas bara på den här telefonen.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }
            .tint(Theme.accent)
            .scrollContentBackground(.hidden)
            .background(ScreenBackground())
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.fontWeight(.bold)
                }
            }
            .onChange(of: skipBack) { _, _ in player.applySkipIntervals() }
            .onChange(of: skipForward) { _, _ in player.applySkipIntervals() }
            .sheet(isPresented: $showLogin) {
                AdminLoginView(onSuccess: { message = "Inloggad som admin" })
                    .environmentObject(catalog).preferredColorScheme(.dark)
            }
            .sheet(isPresented: $showAdmin) {
                AdminView().environmentObject(catalog).environmentObject(library).preferredColorScheme(.dark)
            }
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
                    dismiss()
                }
            } message: {
                Text("Alla poddar, nedladdningar och inställningar tas bort. Det går inte att ångra.")
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}

struct StatColumn: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).foregroundStyle(Theme.accent2).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct StatBox: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
