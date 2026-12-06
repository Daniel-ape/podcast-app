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

            PrimaryButton(title: page == 0 ? "Kom igång" : "Börja lyssna") {
                if page == 0 {
                    withAnimation(.easeInOut(duration: 0.3)) { page = 1 }
                } else {
                    finish()
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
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
            Spacer()
            Image("Mark")
                .resizable()
                .scaledToFit()
                .frame(width: 92, height: 92)
                .accessibilityHidden(true)
            Text("Athena")
                .font(.system(size: 44, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.accent2)
                .padding(.top, 28)
            Text("Utvalda poddar, samlade på ett ställe.")
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            Spacer()
            HStack(spacing: 28) {
                MiniFeature(icon: "safari", text: "Utforska")
                MiniFeature(icon: "play.circle", text: "Fortsätt där\ndu slutade")
                MiniFeature(icon: "arrow.down.circle", text: "Lyssna\nutan nät")
            }
            .padding(.bottom, 36)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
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
            Text(text)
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
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}
