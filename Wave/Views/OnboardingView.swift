import SwiftUI

/// Välkomstsidan som visas första gången appen öppnas
struct OnboardingView: View {
    var onFinish: () -> Void
    @AppStorage("userName") private var userName = ""
    @State private var page = 0
    @State private var name = ""
    @FocusState private var nameFocused: Bool

    private struct Slide {
        let colors: [[Color]]
        let icon: String
        let chips: [(String, String, CGFloat, CGFloat)]
        let title: String
        let text: String
    }

    private static let purple = [Color(red: 0.42, green: 0.29, blue: 0.91), Color(red: 0.61, green: 0.48, blue: 1.0)]
    private static let pink = [Theme.accent, Color(red: 1.0, green: 0.60, blue: 0.48)]
    private static let teal = [Color(red: 0.12, green: 0.62, blue: 0.54), Color(red: 0.37, green: 0.83, blue: 0.72)]
    private static let blue = [Color(red: 0.18, green: 0.36, blue: 0.89), Color(red: 0.42, green: 0.55, blue: 1.0)]
    private static let amber = [Color(red: 0.88, green: 0.57, blue: 0.23), Color(red: 0.96, green: 0.76, blue: 0.42)]

    private let slides: [Slide] = [
        Slide(colors: [purple, pink, teal], icon: "headphones",
              chips: [("Följ", "plus", -82, -98), ("Utforska", "safari", 70, 96)],
              title: "Utvalda poddar på ett ställe",
              text: "Utforska poddarna i Audiva och följ dem du gillar – nya avsnitt hamnar direkt på startsidan."),
        Slide(colors: [pink, blue, amber], icon: "play.fill",
              chips: [("35 min kvar", "clock", -70, 92), ("Kö", "list.bullet", 96, -96)],
              title: "Fortsätt där du slutade",
              text: "Audiva kommer ihåg var du är i varje avsnitt, och kön spelar nästa automatiskt."),
        Slide(colors: [teal, purple, pink], icon: "moon.fill",
              chips: [("1,5×", "play.fill", -80, -98), ("AirPlay", "airplayaudio", 76, 100)],
              title: "Lyssna precis som du vill",
              text: "Ändra hastighet, ställ en sovtimer, hoppa över intron och spela i högtalaren med AirPlay.")
    ]

    private var lastIndex: Int { slides.count }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            Circle().fill(Self.purple[0]).frame(width: 460).blur(radius: 110).opacity(0.5)
                .offset(x: -190, y: -330).ignoresSafeArea()
            Circle().fill(Theme.accent).frame(width: 460).blur(radius: 110).opacity(0.4)
                .offset(x: 200, y: 360).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 8) {
                        Image("Logo").resizable().scaledToFill()
                            .frame(width: 32, height: 32)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("Audiva").font(.headline.weight(.heavy))
                    }
                    .accessibilityElement(children: .combine)
                    Spacer()
                    Button("Hoppa över") { withAnimation(.easeInOut) { page = lastIndex } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                        .frame(minHeight: 44)
                        .opacity(page == lastIndex ? 0 : 1)
                }
                .padding(.horizontal, 20)

                TabView(selection: $page) {
                    ForEach(slides.indices, id: \.self) { i in
                        slideView(slides[i]).tag(i)
                    }
                    nameView.tag(lastIndex)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(0...lastIndex, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? Theme.accent : Color.white.opacity(0.2))
                            .frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .animation(.spring(response: 0.3), value: page)
                .padding(.bottom, 18)

                Button {
                    if page < lastIndex {
                        withAnimation(.easeInOut) { page += 1 }
                    } else {
                        finish()
                    }
                } label: {
                    Text(page < lastIndex ? "Fortsätt" : "Kom igång")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .onAppear { name = userName }
    }

    private func slideView(_ s: Slide) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            ZStack {
                let sizes: [CGFloat] = [128, 118, 104]
                let offsets: [(CGFloat, CGFloat)] = [(-40, -20), (40, -38), (0, 50)]
                let angles: [Double] = [-10, 9, -3]
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: s.colors[i], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: sizes[i], height: sizes[i])
                        .rotationEffect(.degrees(angles[i]))
                        .offset(x: offsets[i].0, y: offsets[i].1)
                        .shadow(color: .black.opacity(0.5), radius: 20, x: 0, y: 16)
                }
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
                    .frame(width: 92, height: 92)
                    .overlay(Image(systemName: s.icon).font(.system(size: 38, weight: .semibold)).foregroundStyle(.white))
                ForEach(0..<s.chips.count, id: \.self) { i in
                    let c = s.chips[i]
                    Label(c.0, systemImage: c.1)
                        .font(.footnote.weight(.bold))
                        .padding(.horizontal, 13)
                        .frame(height: 34)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .offset(x: c.2, y: c.3)
                }
            }
            .frame(width: 240, height: 240)
            .accessibilityHidden(true)

            Text(s.title)
                .font(.system(size: 30, weight: .heavy))
                .multilineTextAlignment(.center)
                .padding(.top, 34)
            Text(s.text)
                .font(.body)
                .foregroundStyle(Color(white: 0.74))
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            Spacer(minLength: 10)
        }
        .padding(.horizontal, 32)
    }

    private var nameView: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            ProfileAvatar(name: name, size: 96)
                .shadow(color: Theme.accent.opacity(0.35), radius: 20, x: 0, y: 12)
            Text("Vad heter du?")
                .font(.system(size: 30, weight: .heavy))
                .padding(.top, 28)
            Text("Namnet visas i din profil. Du kan ändra det när du vill.")
                .font(.body)
                .foregroundStyle(Color(white: 0.74))
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            TextField("Ditt namn", text: $name)
                .font(.headline)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit { finish() }
                .frame(height: 52)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(nameFocused ? Theme.accent : Color.white.opacity(0.12), lineWidth: 1.5))
                .frame(maxWidth: 300)
                .padding(.top, 22)
            Spacer(minLength: 10)
        }
        .padding(.horizontal, 32)
    }

    private func finish() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { userName = trimmed }
        onFinish()
    }
}
