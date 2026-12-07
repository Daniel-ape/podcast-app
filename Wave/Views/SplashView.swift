import SwiftUI

/// Uppstartsanimation: bara ugglan. Den tonar fram med ett svagt guldsken, vilar kort
/// och växer sedan lite medan den bleknar bort mot appen.
struct SplashView: View {
    var onFinish: () -> Void
    @State private var start = Date()
    @State private var done = false

    static let total: Double = 1.9

    var body: some View {
        TimelineView(.animation(paused: done)) { ctx in
            let t = Shot.screen == "splash" ? 1.0 : ctx.date.timeIntervalSince(start)
            SplashFrame(t: t)
        }
        .accessibilityHidden(true)
        .task {
            start = Date()
            if Shot.screen == "splash" { return }
            try? await Task.sleep(nanoseconds: UInt64(Self.total * 1_000_000_000))
            done = true
            onFinish()
        }
    }
}

/// Hur animationen ser ut vid tiden t (sekunder). Samma kurvor som på Android.
private struct SplashFrame: View {
    let t: Double

    var body: some View {
        let appear = Ease.out(t / 0.7)
        let glow = Ease.out((t - 0.15) / 0.9)
        let out = Ease.inOut((t - 1.45) / 0.45)

        ZStack {
            Theme.bg.ignoresSafeArea()

            RadialGradient(colors: [Theme.accent.opacity(0.18 * glow), .clear], center: .center, startRadius: 0, endRadius: 150)
                .frame(width: 360, height: 360)

            Image("Mark")
                .resizable()
                .scaledToFit()
                .frame(width: 104, height: 104)
                .scaleEffect(0.88 + 0.12 * appear + 0.08 * out)
                .opacity(appear)
        }
        .opacity(1 - out)
    }
}

/// Små kurvor för animationen. Alla tar ett värde (klipps till 0…1) och ger 0…1.
enum Ease {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func out(_ x: Double) -> Double { let p = clamp(x); return 1 - pow(1 - p, 3) }
    static func `in`(_ x: Double) -> Double { let p = clamp(x); return p * p * p }
    static func inOut(_ x: Double) -> Double { let p = clamp(x); return p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2 }
    static func outBack(_ x: Double) -> Double {
        let p = clamp(x); let c1 = 1.4, c3 = c1 + 1
        return 1 + c3 * pow(p - 1, 3) + c1 * pow(p - 1, 2)
    }
}
