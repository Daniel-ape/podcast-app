import SwiftUI

/// Liquid Glass på iOS 26 och senare, vanlig bakgrund på äldre iOS
extension View {
    @ViewBuilder
    func glassCircle(active: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(active ? Glass.regular.tint(Theme.accent.opacity(0.35)).interactive() : Glass.regular.interactive(),
                             in: Circle())
        } else {
            self.background(Color.white.opacity(active ? 0.16 : 0.1), in: Circle())
        }
    }

    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.interactive(), in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

/// Bakgrund för huvudsidorna: midnattsblått med ett svagt sken uppifrån, som i logon
struct ScreenBackground: View {
    @ObservedObject private var tint = DynamicTint.shared

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg
            switch AppTheme.current {
            case .oled:
                // Helt svart, inget sken
                EmptyView()
            case .dynamic:
                // Omslagets färg uppifrån, som en mjuk glöd som tonar ut
                LinearGradient(colors: [(tint.color ?? Color(red: 0.10, green: 0.20, blue: 0.46)).opacity(0.75), .clear],
                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.65))
            case .athena:
                RadialGradient(colors: [Color(red: 0.10, green: 0.20, blue: 0.46).opacity(0.55), .clear],
                               center: .topLeading, startRadius: 10, endRadius: 520)
                RadialGradient(colors: [Theme.accent.opacity(0.10), .clear],
                               center: .topTrailing, startRadius: 10, endRadius: 360)
            case .christmas:
                RadialGradient(colors: [Color(red: 0.75, green: 0.10, blue: 0.14).opacity(0.38), .clear],
                               center: .topLeading, startRadius: 10, endRadius: 460)
                RadialGradient(colors: [Color(red: 0.10, green: 0.55, blue: 0.30).opacity(0.30), .clear],
                               center: .topTrailing, startRadius: 10, endRadius: 420)
                FallingSnow()
            case .newyear:
                RadialGradient(colors: [Color(red: 0.95, green: 0.78, blue: 0.40).opacity(0.28), .clear],
                               center: .top, startRadius: 10, endRadius: 480)
                RadialGradient(colors: [Color(red: 0.45, green: 0.25, blue: 0.85).opacity(0.30), .clear],
                               center: .topLeading, startRadius: 10, endRadius: 420)
                TwinklingStars()
            case .goldenhour:
                LinearGradient(stops: [.init(color: Color(red: 1.0, green: 0.62, blue: 0.25).opacity(0.55), location: 0),
                                       .init(color: Color(red: 0.90, green: 0.32, blue: 0.42).opacity(0.38), location: 0.28),
                                       .init(color: Color(red: 0.40, green: 0.16, blue: 0.40).opacity(0.18), location: 0.5),
                                       .init(color: .clear, location: 0.75)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(red: 1.0, green: 0.85, blue: 0.55).opacity(0.35), .clear],
                               center: UnitPoint(x: 0.8, y: 0.02), startRadius: 4, endRadius: 260)
            case .aurora:
                AuroraGlow()
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Zoom-övergångar (iOS 18+): omslaget växer ut till nästa sida, som i Apple Podcasts

private struct ZoomNamespaceKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    var zoomNS: Namespace.ID? {
        get { self[ZoomNamespaceKey.self] }
        set { self[ZoomNamespaceKey.self] = newValue }
    }
}

/// Markerar en vy som startpunkt för zoom-övergången
struct ZoomSource: ViewModifier {
    @Environment(\.zoomNS) private var ns
    let id: String

    func body(content: Content) -> some View {
        if let ns {
            content.matchedTransitionSource(id: id, in: ns)
        } else {
            content
        }
    }
}

/// Sidan som zoomar fram från sin startpunkt
struct ZoomDestination: ViewModifier {
    @Environment(\.zoomNS) private var ns
    let id: String

    func body(content: Content) -> some View {
        // Sidor glider in från höger (vanlig iOS-push) i stället för att zooma fram
        content
    }
}

extension View {
    func zoomSource(_ id: String) -> some View { modifier(ZoomSource(id: id)) }
    func zoomDestination(_ id: String) -> some View { modifier(ZoomDestination(id: id)) }
    @ViewBuilder func zoomSource(_ id: String, when on: Bool) -> some View {
        if on { zoomSource(id) } else { self }
    }
}

/// NavigationStack som delar ut zoom-namnrymden till sina sidor
struct ZoomStack<Content: View>: View {
    let ns: Namespace.ID
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack { content() }
            .environment(\.zoomNS, ns)
    }
}

// MARK: - Liquid Glass på knappar

extension View {
    /// Knappens bakgrund som Liquid Glass på iOS 26 och senare.
    /// `fallback` är den vanliga bakgrunden på äldre iOS; `tint` färgar glaset (t.ex. guld för huvudknappar).
    @ViewBuilder
    func glassButton<S: Shape>(_ fallback: Color, tint: Color? = nil, in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(tint.map { Glass.regular.tint($0).interactive() } ?? Glass.regular.interactive(), in: shape)
        } else {
            self.background(fallback, in: shape)
        }
    }
}

extension View {
    /// Rutor som glider upp: Liquid Glass på iOS 26 och senare (systemets eget), annars appens mörka bakgrund
    @ViewBuilder
    func glassSheetBackground() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            self.presentationBackground(Theme.card)
        }
    }
}


// MARK: - Bakgrunder för temana Jul, Nyår och Norrsken

/// Snö som faller sakta (står still med "Minska rörelse")
struct FallingSnow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let flakes: [(x: Double, speed: Double, size: Double, drift: Double, phase: Double)] = (0..<46).map { i in
        let r = { (k: Double) in (sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453).truncatingRemainder(dividingBy: 1).magnitude }
        return (r(1), 18 + r(2) * 34, 1.2 + r(3) * 2.6, 8 + r(4) * 18, r(5))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { ctx in
            Canvas { g, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                for f in flakes {
                    let h = size.height + 20
                    let y = (f.phase * h + t * f.speed).truncatingRemainder(dividingBy: h) - 10
                    let x = f.x * size.width + sin(t * 0.6 + f.phase * 6) * f.drift
                    let fade = max(0, 1 - y / (size.height * 0.85))
                    g.fill(Path(ellipseIn: CGRect(x: x, y: y, width: f.size, height: f.size)),
                           with: .color(.white.opacity(0.55 * fade)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Små guldstjärnor som glittrar, högst upp på skärmen
struct TwinklingStars: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let stars: [(x: Double, y: Double, size: Double, phase: Double)] = (0..<34).map { i in
        let r = { (k: Double) in (sin(Double(i) * 91.345 + k * 47.853) * 24634.6345).truncatingRemainder(dividingBy: 1).magnitude }
        return (r(1), r(2) * 0.42, 1 + r(3) * 2.4, r(4) * 6.28)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { ctx in
            Canvas { g, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                for s in stars {
                    let a = 0.25 + 0.6 * (0.5 + 0.5 * sin(t * 1.6 + s.phase))
                    let c = CGPoint(x: s.x * size.width, y: s.y * size.height)
                    let color = Color(red: 1.0, green: 0.88, blue: 0.62).opacity(a * (1 - s.y))
                    g.fill(Path(ellipseIn: CGRect(x: c.x - s.size / 2, y: c.y - s.size / 2, width: s.size, height: s.size)), with: .color(color))
                    if s.size > 2.6 {
                        // De största får ett litet kors, som ett glitter
                        var p = Path()
                        p.move(to: CGPoint(x: c.x - s.size * 2.2, y: c.y)); p.addLine(to: CGPoint(x: c.x + s.size * 2.2, y: c.y))
                        p.move(to: CGPoint(x: c.x, y: c.y - s.size * 2.2)); p.addLine(to: CGPoint(x: c.x, y: c.y + s.size * 2.2))
                        g.stroke(p, with: .color(color.opacity(0.6)), lineWidth: 0.6)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Norrsken: gröna och turkosa band som rör sig sakta högst upp
struct AuroraGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let w = geo.size.width
                ZStack {
                    Ellipse().fill(Color(red: 0.20, green: 0.95, blue: 0.55).opacity(0.30))
                        .frame(width: w * 1.3, height: 220)
                        .rotationEffect(.degrees(-12 + sin(t * 0.25) * 6))
                        .offset(x: sin(t * 0.18) * 40, y: 40)
                    Ellipse().fill(Color(red: 0.10, green: 0.70, blue: 0.85).opacity(0.26))
                        .frame(width: w * 1.1, height: 180)
                        .rotationEffect(.degrees(10 + cos(t * 0.21) * 5))
                        .offset(x: cos(t * 0.15) * 50, y: 120)
                    Ellipse().fill(Color(red: 0.55, green: 0.35, blue: 0.95).opacity(0.18))
                        .frame(width: w * 0.9, height: 140)
                        .offset(x: w * 0.25 + sin(t * 0.2) * 30, y: 10)
                }
                .frame(width: w, height: 360, alignment: .top)
                .blur(radius: 60)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
