import SwiftUI

/// Uppstartsanimation (ca 1,5 s), enligt "ATHENA – startanimation v3":
/// 1. ugglan avslöjas nerifrån på ljus bakgrund, med slutna ögon,
/// 2. kort paus,
/// 3. ögonen öppnas samtidigt som en blå yta växer ut från mitten och tar över skärmen.
/// Sedan tonar allt bort mot appen.
struct SplashView: View {
    var onFinish: () -> Void
    @State private var start = Date()
    @State private var done = false

    /// Hela animationen tar 2,85 s (samma rörelser som v3, bara lugnare)
    static let total: Double = 2.85
    static let slow: Double = 2.85 / 1.85
    static let light = Color(red: 0xF3 / 255, green: 0xEE / 255, blue: 0xE2 / 255)

    var body: some View {
        TimelineView(.animation(paused: done)) { ctx in
            let t = Shot.screen == "splash" ? 0.75 : ctx.date.timeIntervalSince(start) / Self.slow
            SplashFrame(t: t)
        }
        .ignoresSafeArea()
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

    private static let expoOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.16, y: 1), endControlPoint: UnitPoint(x: 0.3, y: 1))
    private static let popOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 1.4), endControlPoint: UnitPoint(x: 0.5, y: 1))

    private func curve(_ c: UnitCurve, _ x: Double) -> Double { c.value(at: min(1, max(0, x))) }

    var body: some View {
        let reveal = curve(Self.expoOut, (t - 0.05) / 0.45)
        let eye = curve(Self.popOut, (t - 0.5) / 0.45)
        let wipe = curve(Self.expoOut, (t - 0.5) / 1.0)
        let out = Ease.inOut((t - 1.55) / 0.3)

        GeometryReader { geo in
            let w = min(min(geo.size.width, geo.size.height) * 0.52, 300)
            let h = w * 700 / 724
            let r = 0.8 * (geo.size.width * geo.size.width + geo.size.height * geo.size.height).squareRoot() / 2.squareRoot()

            ZStack {
                // Ljus yta med mörk uggla som avslöjas nerifrån
                SplashView.light
                OwlMark(color: Theme.bg, eye: eye)
                    .frame(width: w, height: h)
                    .mask(alignment: .bottom) { Rectangle().frame(height: h * reveal) }
                    .scaleEffect(0.96 + 0.04 * reveal)
                    .offset(y: 26 * (1 - reveal))
                    .blur(radius: 8 * (1 - reveal))
                    .opacity(reveal)

                // Blå yta som växer ut från mitten, med ljus uggla
                ZStack {
                    Theme.bg
                    OwlMark(color: SplashView.light, eye: eye).frame(width: w, height: h)
                }
                .mask { Circle().frame(width: 2 * r * wipe, height: 2 * r * wipe) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .opacity(1 - out)
    }
}

/// Ugglan ritad som i logotypens SVG (viewBox 150 170 724 700). eye = 0 ger slutna ögon, 1 öppna.
struct OwlMark: View {
    var color: Color
    var eye: Double

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 724, size.height / 700)
            let ox = (size.width - 724 * s) / 2 - 150 * s
            let oy = (size.height - 700 * s) / 2 - 170 * s
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
            func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
                Path(ellipseIn: CGRect(x: ox + (x - r) * s, y: oy + (y - r) * s, width: 2 * r * s, height: 2 * r * s))
            }

            ctx.drawLayer { l in
                var body = Path()
                body.move(to: p(240, 796))
                body.addLine(to: p(406, 226)); body.addLine(to: p(512, 304))
                body.addLine(to: p(618, 226)); body.addLine(to: p(784, 796))
                body.closeSubpath()
                l.fill(body, with: .color(color))
                l.stroke(body, with: .color(color), style: StrokeStyle(lineWidth: 20 * s, lineJoin: .round))

                // Hål: dörrvalvet, ögonen och näbben
                l.blendMode = .destinationOut
                var door = Path()
                door.move(to: p(392, 820)); door.addLine(to: p(392, 740))
                for i in 1...32 {
                    let a = Double.pi + Double.pi * Double(i) / 32
                    door.addLine(to: p(512 + 120 * cos(a), 740 + 120 * sin(a)))
                }
                door.addLine(to: p(632, 820)); door.closeSubpath()
                l.fill(door, with: .color(.black))

                if eye > 0.001 {
                    l.fill(circle(438, 474, 56 * eye), with: .color(.black))
                    l.fill(circle(586, 474, 56 * eye), with: .color(.black))
                    var beak = Path()
                    beak.move(to: p(512 - 22 * eye, 572 - 24 * eye))
                    beak.addLine(to: p(512 + 22 * eye, 572 - 24 * eye))
                    beak.addLine(to: p(512, 572 + 24 * eye))
                    beak.closeSubpath()
                    l.fill(beak, with: .color(.black))

                    l.blendMode = .normal
                    l.fill(circle(438, 474, 26 * eye), with: .color(color))
                    l.fill(circle(586, 474, 26 * eye), with: .color(color))
                }
            }
        }
    }
}

/// Små kurvor för animationen. Alla tar ett värde (klipps till 0…1) och ger 0…1.
enum Ease {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func out(_ x: Double) -> Double { let p = clamp(x); return 1 - pow(1 - p, 3) }
    static func inOut(_ x: Double) -> Double { let p = clamp(x); return p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2 }
}
