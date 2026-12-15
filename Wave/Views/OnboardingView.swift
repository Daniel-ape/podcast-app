import SwiftUI

/// Välkomstsidan som visas första gången appen öppnas. Stilren: två sidor, inga rörliga effekter.
struct OnboardingView: View {
    var onFinish: () -> Void
    @AppStorage("userName") private var userName = ""
    @State private var page = 0
    @State private var name = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcomePage.tag(0)
                namePage.tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? Theme.accent : Color.white.opacity(0.18))
                        .frame(width: i == page ? 18 : 6, height: 6)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: page)
            .padding(.bottom, 22)
            .accessibilityHidden(true)

            Group {
                if page == 0 {
                    // Konton kommer senare – knapparna syns men går inte att trycka på än
                    VStack(spacing: 10) {
                        SoonButton(title: "Skapa konto", filled: true)
                        SoonButton(title: "Logga in", filled: false)
                        Button {
                            withAnimation(.easeInOut(duration: 0.3)) { page = 1 }
                        } label: {
                            Text("Fortsätt utan konto")
                                .font(.headline)
                                .foregroundStyle(Theme.accent2)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                    }
                } else {
                    PrimaryButton(title: "Börja lyssna") { finish() }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        // iPad: allt samlas i mitten i stället för att dras ut över hela skärmen
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        // Hoppa över syns alltid uppe till höger, så att man aldrig fastnar på en sida
        .overlay(alignment: .topTrailing) {
            Button { finish() } label: {
                Tx("Hoppa över")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .padding(.top, 8)
            .padding(.trailing, 8)
        }
        .background { OnboardingBackground() }
        .preferredColorScheme(.dark)
        .onAppear {
            name = userName
            if let p = Shot.onboardingPage { page = min(p, 1) }
        }
    }

    // MARK: Sida 1

    private var welcomePage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            HStack(spacing: 12) {
                Image("Mark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 46, height: 46)
                Text("Athena")
                    .font(.system(size: 42, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.accent2)
            }
            .accessibilityElement(children: .combine)
            Text("The home of voices")
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .padding(.top, 12)
            WelcomeGrid()
                .padding(.top, 40)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Sida 2

    private var namePage: some View {
        VStack(spacing: 0) {
            Spacer()
            Text("Vad heter du?")
                .font(.system(size: 30, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.accent2)
            Text("Visas i din profil. Du kan hoppa över.")
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .padding(.top, 8)
            TextField("", text: $name, prompt: Text("Ditt namn").foregroundStyle(Theme.secondary.opacity(0.6)))
                .font(.title3)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit { finish() }
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(nameFocused ? Theme.accent : Color.white.opacity(0.15))
                        .frame(height: 1)
                }
                .frame(maxWidth: 280)
                .padding(.top, 36)
            // Knappen direkt under fältet, så den syns ovanför tangentbordet (på iPad låg den annars dold under det)
            if nameFocused {
                PrimaryButton(title: "Börja lyssna") { finish() }
                    .frame(maxWidth: 320)
                    .padding(.top, 24)
                    .transition(.opacity)
            }
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .contentShape(Rectangle())
        .onTapGesture { nameFocused = false }
    }

    private func finish() {
        nameFocused = false
        // Stäng tangentbordet helt (på iPad kunde det ligga kvar och blockera)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { userName = trimmed }
        onFinish()
    }
}

private struct MiniFeature: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(Theme.accent)
            Tx(text)
                .font(.caption)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize()
        }
        .frame(width: 84)
        .accessibilityElement(children: .combine)
    }
}

/// Stilla bakgrund: midnattsblått med ett svagt ljus uppifrån
private struct OnboardingBackground: View {
    var body: some View {
        Theme.bg.ignoresSafeArea()
    }
}

/// Stor knapp i Athenas guld
struct PrimaryButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Tx(title)
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .glassButton(Theme.accent, tint: Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

/// Rutnät med poddomslag från katalogen, blandat med kategorirutor (som i Podme)
private struct WelcomeGrid: View {
    @EnvironmentObject var catalog: CatalogService

    private static let categories: [(String, String, Color, Color)] = [
        ("True crime", "magnifyingglass", Color(red: 0.11, green: 0.16, blue: 0.33), Color(red: 0.17, green: 0.29, blue: 0.56)),
        ("Humor", "face.smiling", Color(red: 0.23, green: 0.12, blue: 0.17), Color(red: 0.48, green: 0.23, blue: 0.33)),
        ("Historia", "book.closed", Color(red: 0.06, green: 0.18, blue: 0.31), Color(red: 0.18, green: 0.42, blue: 0.63)),
        ("Samtal", "bubble.left", Color(red: 0.42, green: 0.35, blue: 0.18), Color(red: 0.79, green: 0.70, blue: 0.49)),
        ("Vetenskap", "flask", Color(red: 0.13, green: 0.15, blue: 0.25), Color(red: 0.29, green: 0.33, blue: 0.50)),
        ("Sport", "trophy", Color(red: 0.18, green: 0.14, blue: 0.25), Color(red: 0.36, green: 0.29, blue: 0.53)),
        ("Hälsa", "heart", Color(red: 0.07, green: 0.23, blue: 0.23), Color(red: 0.17, green: 0.48, blue: 0.45)),
        ("Teknik", "cpu", Color(red: 0.11, green: 0.16, blue: 0.33), Color(red: 0.17, green: 0.29, blue: 0.56)),
        ("Kultur", "theatermasks", Color(red: 0.29, green: 0.23, blue: 0.10), Color(red: 0.62, green: 0.53, blue: 0.31)),
        ("Nyheter", "newspaper", Color(red: 0.06, green: 0.18, blue: 0.31), Color(red: 0.18, green: 0.42, blue: 0.63)),
        ("Ekonomi", "briefcase", Color(red: 0.13, green: 0.15, blue: 0.25), Color(red: 0.29, green: 0.33, blue: 0.50)),
        ("Fritid", "sun.max", Color(red: 0.42, green: 0.35, blue: 0.18), Color(red: 0.79, green: 0.70, blue: 0.49)),
        ("Familj", "person.2", Color(red: 0.23, green: 0.12, blue: 0.17), Color(red: 0.48, green: 0.23, blue: 0.33)),
        ("Musik", "music.note", Color(red: 0.18, green: 0.14, blue: 0.25), Color(red: 0.36, green: 0.29, blue: 0.53)),
        ("Lärande", "graduationcap", Color(red: 0.07, green: 0.23, blue: 0.23), Color(red: 0.17, green: 0.48, blue: 0.45)),
        ("Politik", "building.columns", Color(red: 0.29, green: 0.23, blue: 0.10), Color(red: 0.62, green: 0.53, blue: 0.31))
    ]

    private enum Tile { case cover(String), category(Int) }

    /// 24 rutor: omslag fördelade jämnt (fyra per podd när katalogen är liten), resten kategorier
    private var tiles: [Tile] {
        let covers = catalog.podcasts.compactMap { $0.artworkURL }
        let coverSlots = covers.isEmpty ? 0 : min(24, max(covers.count, min(covers.count * 4, 24)))
        // Omslagen hamnar på platser som syns mitt på skärmen först
        let priority = [2, 9, 13, 20, 3, 8, 14, 19, 1, 10, 15, 21, 4, 7, 12, 18, 0, 6, 16, 22, 5, 11, 17, 23]
        let coverAt = Set(priority.prefix(coverSlots))
        var out: [Tile] = []
        var c = 0, k = 0
        for i in 0..<24 {
            if coverAt.contains(i) {
                out.append(.cover(covers[c % covers.count])); c += 1
            } else {
                out.append(.category(k % Self.categories.count)); k += 1
            }
        }
        return out
    }

    var body: some View {
        let all = tiles
        let offsets: [CGFloat] = [-40, -88, -20, -70]
        // Rutnätet ligger i en overlay så att det inte gör sidan bredare än skärmen
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 4 * 88 + 3 * 10)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<4, id: \.self) { r in
                        HStack(spacing: 10) {
                            ForEach(0..<6, id: \.self) { i in
                                tile(all[r * 6 + i])
                            }
                        }
                        .fixedSize()
                        .offset(x: offsets[r])
                    }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func tile(_ t: Tile) -> some View {
        switch t {
        case .cover(let url):
            Artwork(url: url, size: 88, radius: 14)
        case .category(let i):
            let c = Self.categories[i]
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [c.2, c.3], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: c.1)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(10)
                Tx(c.0)
                    .font(.system(size: 12.5, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(10)
            }
            .frame(width: 88, height: 88)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

/// Knapp för något som inte finns än: syns, men är avstängd och märkt "Kommer snart"
private struct SoonButton: View {
    let title: String
    let filled: Bool

    var body: some View {
        HStack(spacing: 8) {
            Tx(title).font(.headline)
            Text("Kommer snart")
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.12), in: Capsule())
        }
        .foregroundStyle(filled ? Theme.onAccent.opacity(0.75) : Color.white.opacity(0.45))
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(filled ? Theme.accent.opacity(0.45) : Color.white.opacity(0.04))
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(filled ? 0 : 0.12), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), kommer snart")
        .accessibilityAddTraits(.isStaticText)
    }
}
