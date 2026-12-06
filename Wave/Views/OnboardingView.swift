import SwiftUI

/// Välkomstsidan som visas första gången appen öppnas
struct OnboardingView: View {
    var onFinish: () -> Void
    @AppStorage("userName") private var userName = ""
    @State private var page = 0
    @State private var name = ""
    @FocusState private var nameFocused: Bool

    private let lastIndex = 3

    var body: some View {
        VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Hoppa över") { withAnimation(.smooth) { page = lastIndex } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                        .frame(minHeight: 44)
                        .opacity(page == 0 || page == lastIndex ? 0 : 1)
                        .animation(.easeInOut, value: page)
                }
                .padding(.horizontal, 20)

                TabView(selection: $page) {
                    HeroPage(active: page == 0).tag(0)
                    FeaturePage(
                        title: "Utvalda poddar,\nsamlade på ett ställe",
                        text: "Utforska poddarna i Athena och följ dem du gillar. Nya avsnitt hamnar direkt på startsidan.",
                        active: page == 1
                    ) { FollowIllustration(active: page == 1) }
                    .tag(1)
                    FeaturePage(
                        title: "Lyssna precis\nsom du vill",
                        text: "Fortsätt där du slutade, ändra hastighet, ställ en sovtimer och ladda ner för att lyssna utan nät.",
                        active: page == 2
                    ) { PlayerIllustration(active: page == 2) }
                    .tag(2)
                    nameView.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                PageDots(count: lastIndex + 1, page: page)
                    .padding(.bottom, 20)

                PrimaryButton(title: buttonTitle) {
                    if page < lastIndex {
                        withAnimation(.smooth) { page += 1 }
                    } else {
                        finish()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 14)
        }
        // Bakgrunden ligger bakom och påverkar inte bredden (skenen är större än skärmen)
        .background { AuroraBackground() }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: page)
        .onAppear {
            name = userName
            if let p = Shot.onboardingPage { page = min(p, lastIndex) }
        }
    }

    private var buttonTitle: String {
        switch page {
        case 0: return "Kom igång"
        case lastIndex: return name.trimmingCharacters(in: .whitespaces).isEmpty ? "Hoppa över och börja" : "Börja lyssna"
        default: return "Fortsätt"
        }
    }

    private var nameView: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            ProfileAvatar(name: name, size: 104)
                .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
                .shadow(color: Theme.accent.opacity(0.55), radius: 30, x: 0, y: 14)
                .animation(.spring(response: 0.35), value: name.isEmpty)
            Text("Vad heter du?")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .padding(.top, 30)
            Text("Namnet visas i din profil. Du kan ändra det när du vill.")
                .font(.body)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            TextField("", text: $name, prompt: Text("Ditt namn").foregroundStyle(Theme.secondary.opacity(0.7)))
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit { finish() }
                .frame(height: 58)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(nameFocused ? Theme.accent : Color.white.opacity(0.12), lineWidth: 1.5))
                .frame(maxWidth: 320)
                .padding(.top, 26)
            Spacer(minLength: 10)
        }
        .padding(.horizontal, 32)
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

// MARK: - Sidor

/// Första sidan: logon med ett glödande sken och ljudvågor
private struct HeroPage: View {
    let active: Bool
    @State private var shown = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            ZStack {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 220, height: 220)
                    .blur(radius: 70)
                    .opacity(shown ? 0.55 : 0)
                PulseRings(active: active)
                Image("Logo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 132, height: 132)
                    .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.02)],
                                               startPoint: .top, endPoint: .bottom), lineWidth: 1))
                    .shadow(color: Theme.accent.opacity(0.6), radius: 30, x: 0, y: 18)
                    .scaleEffect(shown ? 1 : 0.6)
                    .opacity(shown ? 1 : 0)
            }
            .frame(height: 260)
            .accessibilityHidden(true)

            Text("Välkommen till")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.secondary)
                .padding(.top, 18)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 12)
            Text("Athena")
                .font(.system(size: 54, weight: .heavy, design: .rounded))
                .foregroundStyle(LinearGradient(colors: [.white, Theme.accent2], startPoint: .top, endPoint: .bottom))
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 16)
            SoundBars(active: active)
                .frame(width: 120, height: 34)
                .padding(.top, 14)
                .opacity(shown ? 1 : 0)
            Text("Dina poddar, snyggt samlade.\nLyssna var och när du vill.")
                .font(.body)
                .foregroundStyle(Color.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.top, 16)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 20)
            Spacer(minLength: 10)
        }
        .padding(.horizontal, 32)
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.1)) { shown = true }
        }
    }
}

private struct FeaturePage<Illustration: View>: View {
    let title: String
    let text: String
    let active: Bool
    @ViewBuilder var illustration: () -> Illustration

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            illustration()
                .frame(height: 300)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .padding(.top, 26)
                .opacity(active ? 1 : 0.3)
                .offset(y: active ? 0 : 14)
            Text(text)
                .font(.body)
                .foregroundStyle(Color.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.top, 12)
                .opacity(active ? 1 : 0)
            Spacer(minLength: 10)
        }
        .padding(.horizontal, 32)
        .animation(.spring(response: 0.6, dampingFraction: 0.85), value: active)
    }
}

// MARK: - Illustrationer

/// Tre poddkort i glas, det mittersta med en Följ-knapp
private struct FollowIllustration: View {
    let active: Bool
    private let rows: [(String, String, [Color])] = [
        ("Kvällssnack", "Samtal · 42 avsnitt", [Theme.deep, Theme.accent2]),
        ("Historiepodden", "Historia · 318 avsnitt", [Color(red: 0.12, green: 0.55, blue: 0.62), Color(red: 0.42, green: 0.85, blue: 0.78)]),
        ("Teknikveckan", "Teknik · 96 avsnitt", [Color(red: 0.85, green: 0.42, blue: 0.30), Color(red: 1.0, green: 0.72, blue: 0.45)])
    ]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(rows.indices, id: \.self) { i in
                let r = rows[i]
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: r.2, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 52, height: 52)
                        .overlay(Image(systemName: "waveform").font(.system(size: 18, weight: .bold)).foregroundStyle(.white.opacity(0.9)))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(r.0).font(.subheadline.weight(.bold))
                        Text(r.1).font(.caption).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    let following = i == 1 && active
                    Label(following ? "Följer" : "Följ", systemImage: following ? "checkmark" : "plus")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(following ? Color.white : Theme.onAccent)
                        .padding(.horizontal, 11)
                        .frame(height: 30)
                        .background(following ? AnyShapeStyle(Color.white.opacity(0.12)) : AnyShapeStyle(Theme.accent), in: Capsule())
                        .contentTransition(.symbolEffect(.replace))
                        .animation(.spring(response: 0.4).delay(0.5), value: active)
                }
                .padding(12)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))
                .scaleEffect(i == 1 ? 1.04 : 0.96)
                .opacity(i == 1 ? 1 : 0.6)
                .offset(x: active ? 0 : CGFloat(i - 1) * 40)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(Double(i) * 0.06), value: active)
            }
        }
        .frame(maxWidth: 340)
    }
}

/// En liten spelare med förloppsring och knappar för hastighet, sovtimer och nedladdning
private struct PlayerIllustration: View {
    let active: Bool

    var body: some View {
        ZStack {
            VStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.brand)
                    .frame(width: 150, height: 150)
                    .overlay(Image(systemName: "headphones").font(.system(size: 54, weight: .semibold)).foregroundStyle(Theme.onAccent))
                    .shadow(color: Theme.accent.opacity(0.5), radius: 24, x: 0, y: 14)
                VStack(spacing: 6) {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.15))
                            Capsule().fill(Color.white).frame(width: g.size.width * (active ? 0.62 : 0.2))
                        }
                    }
                    .frame(width: 200, height: 5)
                    .animation(.easeInOut(duration: 1.2).delay(0.2), value: active)
                    HStack {
                        Text("24:12"); Spacer(); Text("-14:48")
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 200)
                }
                HStack(spacing: 26) {
                    Image(systemName: "gobackward.15")
                    Image(systemName: "pause.fill").font(.system(size: 30))
                        .frame(width: 60, height: 60)
                        .background(Color.white, in: Circle())
                        .foregroundStyle(Theme.bg)
                    Image(systemName: "goforward.30")
                }
                .font(.title2.weight(.semibold))
            }
            .padding(22)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(Color.white.opacity(0.1), lineWidth: 1))

            chip("1,5×", "gauge.with.dots.needle.67percent").offset(x: active ? -128 : -90, y: -96)
            chip("Sovtimer", "moon.fill").offset(x: active ? 124 : 90, y: -40)
            chip("Nedladdat", "arrow.down.circle.fill").offset(x: active ? -118 : -80, y: 86)
        }
        .animation(.spring(response: 0.7, dampingFraction: 0.75), value: active)
        .scaleEffect(0.92)
    }

    private func chip(_ text: String, _ icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.footnote.weight(.bold))
            .padding(.horizontal, 13)
            .frame(height: 36)
            .glassCapsule()
            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
            .opacity(active ? 1 : 0)
    }
}

// MARK: - Delar

/// Mörk bakgrund med långsamt rörliga lila sken
struct AuroraBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                Theme.bg
                Circle().fill(Color(red: 0.10, green: 0.22, blue: 0.52))
                    .frame(width: 540).blur(radius: 120).opacity(0.55)
                    .offset(x: -170 + 40 * sin(t / 5), y: -340 + 30 * cos(t / 6))
                Circle().fill(Theme.accent)
                    .frame(width: 400).blur(radius: 140).opacity(0.22)
                    .offset(x: 190 + 50 * cos(t / 7), y: 360 + 40 * sin(t / 5))
                Circle().fill(Theme.navy)
                    .frame(width: 320).blur(radius: 110).opacity(0.6)
                    .offset(x: 140 * sin(t / 9), y: 40 * cos(t / 8))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Animerade staplar som i logon
private struct SoundBars: View {
    let active: Bool
    private let base: [CGFloat] = [0.45, 0.8, 1.0, 0.65, 0.35, 0.75, 0.5]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !active)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 6) {
                ForEach(base.indices, id: \.self) { i in
                    let wave = 0.55 + 0.45 * sin(t * 3 + Double(i) * 0.9)
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.accent2, Theme.accent], startPoint: .top, endPoint: .bottom))
                        .frame(width: 6, height: max(6, 34 * base[i] * CGFloat(wave)))
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

/// Ringar som sprider sig ut från logon
private struct PulseRings: View {
    let active: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !active)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = (t / 3 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    RoundedRectangle(cornerRadius: 40 + 30 * p, style: .continuous)
                        .stroke(Theme.accent2.opacity(0.45 * (1 - p)), lineWidth: 1.5)
                        .frame(width: 132 + 120 * p, height: 132 + 120 * p)
                }
            }
        }
    }
}

private struct PageDots: View {
    let count: Int
    let page: Int

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == page ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Color.white.opacity(0.2)))
                    .frame(width: i == page ? 26 : 7, height: 7)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
        .accessibilityElement()
        .accessibilityLabel("Sida \(page + 1) av \(count)")
    }
}

/// Stor knapp i Athenas lila, med glas på iOS 26 och senare
struct PrimaryButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .contentTransition(.opacity)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                .shadow(color: Theme.accent.opacity(0.45), radius: 18, x: 0, y: 10)
                .animation(.easeInOut(duration: 0.2), value: title)
        }
        .buttonStyle(PressableStyle())
    }
}
