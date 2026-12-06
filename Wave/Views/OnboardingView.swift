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

            PrimaryButton(title: page == 0 ? "Fortsätt" : "Börja lyssna") {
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
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 20)
            Image("Logo")
                .resizable()
                .scaledToFill()
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1))
                .accessibilityHidden(true)

            Text("Välkommen till")
                .font(.title2.weight(.medium))
                .foregroundStyle(Theme.secondary)
                .padding(.top, 28)
            Text("Athena")
                .font(.system(size: 46, weight: .bold, design: .serif))
                .foregroundStyle(Theme.accent2)
            Text("Utvalda poddar, samlade på ett ställe.")
                .font(.body)
                .foregroundStyle(Color.white.opacity(0.7))
                .padding(.top, 8)

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
                .padding(.vertical, 30)

            VStack(alignment: .leading, spacing: 24) {
                FeatureRow(icon: "safari", title: "Utforska och följ",
                           text: "Nya avsnitt hamnar direkt på startsidan.")
                FeatureRow(icon: "play.circle", title: "Fortsätt där du slutade",
                           text: "Athena kommer ihåg var du är i varje avsnitt.")
                FeatureRow(icon: "arrow.down.circle", title: "Lyssna utan nät",
                           text: "Ladda ner avsnitt och lyssna var du vill.")
            }
            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
    }

    // MARK: Sida 2

    private var namePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 20)
            Text("Vad heter du?")
                .font(.system(size: 34, weight: .bold, design: .serif))
                .foregroundStyle(Theme.accent2)
            Text("Namnet visas i din profil. Du kan hoppa över och ändra det senare.")
                .font(.body)
                .foregroundStyle(Color.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)

            TextField("", text: $name, prompt: Text("Ditt namn").foregroundStyle(Theme.secondary.opacity(0.7)))
                .font(.title3)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit { finish() }
                .padding(.horizontal, 18)
                .frame(height: 56)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(nameFocused ? Theme.accent : Color.white.opacity(0.1), lineWidth: 1))
                .padding(.top, 28)
            Spacer(minLength: 20)
            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

private struct FeatureRow: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(Theme.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Stilla bakgrund: midnattsblått med ett svagt ljus uppifrån
private struct OnboardingBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            LinearGradient(colors: [Theme.navy, Theme.bg], startPoint: .top, endPoint: .center)
        }
        .ignoresSafeArea()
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
