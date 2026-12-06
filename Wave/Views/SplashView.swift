import SwiftUI

/// Uppstartsanimation: ugglan tonar fram, namnet glider upp, sedan bleknar allt bort mot appen.
struct SplashView: View {
    var onFinish: () -> Void
    @State private var markIn = false
    @State private var nameIn = false
    @State private var out = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 22) {
                Image("Mark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .scaleEffect(markIn ? 1 : 0.82)
                    .opacity(markIn ? 1 : 0)
                Text("Athena")
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.accent2)
                    .opacity(nameIn ? 1 : 0)
                    .offset(y: nameIn ? 0 : 10)
            }
            .scaleEffect(out ? 1.06 : 1)
        }
        .opacity(out ? 0 : 1)
        .accessibilityHidden(true)
        .task {
            withAnimation(.easeOut(duration: 0.55)) { markIn = true }
            try? await Task.sleep(nanoseconds: 250_000_000)
            withAnimation(.easeOut(duration: 0.45)) { nameIn = true }
            if Shot.screen == "splash" { return }
            try? await Task.sleep(nanoseconds: 950_000_000)
            withAnimation(.easeIn(duration: 0.35)) { out = true }
            try? await Task.sleep(nanoseconds: 350_000_000)
            onFinish()
        }
    }
}
