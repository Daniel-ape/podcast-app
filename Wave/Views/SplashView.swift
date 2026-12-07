import SwiftUI

/// Uppstartsanimation, "The home of voices":
/// en röst i form av guldstaplar svänger, drar ihop sig och blir ugglan,
/// sedan kommer namnet och sloganen fram och allt tonar bort mot appen.
struct SplashView: View {
    var onFinish: () -> Void
    @State private var start = Date()
    @State private var done = false

    static let total: Double = 2.8

    var body: some View {
        TimelineView(.animation(paused: done)) { ctx in
            let t = Shot.screen == "splash" ? 2.0 : ctx.date.timeIntervalSince(start)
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
        let collapse = Ease.inOut((t - 0.75) / 0.35)
        let mark = Ease.outBack((t - 0.85) / 0.55)
        let markAlpha = Ease.out((t - 0.85) / 0.3)
        let glow = Ease.out((t - 0.85) / 0.9)
        let name = Ease.out((t - 1.15) / 0.55)
        let slogan = Ease.out((t - 1.5) / 0.5)
        let out = Ease.in((t - 2.45) / 0.35)

        ZStack {
            Theme.bg.ignoresSafeArea()

            // Mjukt guldsken bakom ugglan
            RadialGradient(colors: [Theme.accent.opacity(0.22 * glow), .clear], center: .center, startRadius: 0, endRadius: 90 + 90 * glow)
                .frame(width: 400, height: 400)
                .offset(y: -40)

            VStack(spacing: 0) {
                ZStack {
                    // Rösten: sju staplar som rör sig som tal
                    HStack(spacing: 7) {
                        ForEach(0..<7, id: \.self) { i in
                            let appear = Ease.out((t - Double(i) * 0.045) / 0.3)
                            let wave = 0.3 + 0.7 * abs(sin(t * 7.5 + Double(i) * 0.95)) * (1 - 0.35 * abs(Double(i) - 3) / 3)
                            Capsule()
                                .fill(Theme.brand)
                                .frame(width: 6, height: max(6, 64 * wave * appear * (1 - collapse)))
                        }
                    }
                    .scaleEffect(x: 1 - 0.75 * collapse, y: 1)
                    .opacity(1 - collapse)

                    Image("Mark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .scaleEffect(0.6 + 0.4 * mark)
                        .opacity(markAlpha)
                }
                .frame(height: 100)

                Text("Athena")
                    .font(.system(size: 36, weight: .semibold, design: .serif))
                    .tracking(14 * (1 - name))
                    .foregroundStyle(Theme.accent2)
                    .opacity(name)
                    .offset(y: 8 * (1 - name))
                    .padding(.top, 22)

                Text("The home of voices")
                    .font(.subheadline)
                    .tracking(1.2)
                    .foregroundStyle(Theme.secondary)
                    .opacity(slogan)
                    .offset(y: 6 * (1 - slogan))
                    .padding(.top, 8)
            }
            .offset(y: -20)
            .scaleEffect(1 + 0.05 * out)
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
