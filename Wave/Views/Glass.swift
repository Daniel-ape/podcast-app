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
                ChristmasLights()
            case .newyear:
                RadialGradient(colors: [Color(red: 0.95, green: 0.78, blue: 0.40).opacity(0.28), .clear],
                               center: .top, startRadius: 10, endRadius: 480)
                RadialGradient(colors: [Color(red: 0.45, green: 0.25, blue: 0.85).opacity(0.30), .clear],
                               center: .topLeading, startRadius: 10, endRadius: 420)
                TwinklingStars()
                Fireworks()
            case .goldenhour:
                LinearGradient(stops: [.init(color: Color(red: 1.0, green: 0.62, blue: 0.25).opacity(0.55), location: 0),
                                       .init(color: Color(red: 0.90, green: 0.32, blue: 0.42).opacity(0.38), location: 0.28),
                                       .init(color: Color(red: 0.40, green: 0.16, blue: 0.40).opacity(0.18), location: 0.5),
                                       .init(color: .clear, location: 0.75)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(red: 1.0, green: 0.85, blue: 0.55).opacity(0.35), .clear],
                               center: UnitPoint(x: 0.8, y: 0.02), startRadius: 4, endRadius: 260)
                SunHaze()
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

/// Norrsken: mjuka ridåer av ljus som böljar sakta högst upp, med svaga stjärnor bakom
struct AuroraGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let stars: [(x: Double, y: Double, s: Double)] = (0..<40).map { i in
        let r = { (k: Double) in (sin(Double(i) * 37.719 + k * 11.137) * 15731.743).truncatingRemainder(dividingBy: 1).magnitude }
        return (r(1), r(2) * 0.5, 0.8 + r(3) * 1.4)
    }
    private let curtains: [(color: Color, base: Double, height: Double, k: Double, speed: Double, amp: Double, alpha: Double)] = [
        (Color(red: 0.25, green: 1.0, blue: 0.62), 70, 190, 2.1, 0.22, 34, 0.42),
        (Color(red: 0.12, green: 0.80, blue: 0.90), 120, 150, 3.0, -0.17, 26, 0.30),
        (Color(red: 0.62, green: 0.40, blue: 1.0), 30, 120, 1.5, 0.13, 22, 0.24),
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { ctx in
            Canvas { g, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let w = Double(size.width)
                for st in stars {
                    let a: Double = max(0, 0.35 * (1 - st.y * 1.6))
                    let r = CGRect(x: st.x * w, y: st.y * Double(size.height), width: st.s, height: st.s)
                    g.fill(Path(ellipseIn: r), with: .color(.white.opacity(a)))
                }
                g.drawLayer { l in
                    l.addFilter(.blur(radius: 26))
                    for c in curtains {
                        let p = Self.curtain(c.base, c.height, c.k, c.speed, c.amp, w, t)
                        let grad = Gradient(colors: [c.color.opacity(c.alpha * 0.2), c.color.opacity(c.alpha), c.color.opacity(0)])
                        let from = CGPoint(x: 0, y: c.base - c.amp)
                        let to = CGPoint(x: 0, y: c.base + c.height)
                        l.fill(p, with: .linearGradient(grad, startPoint: from, endPoint: to))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Övre kanten på en ridå vid x
    private static func edge(_ x: Double, _ base: Double, _ k: Double, _ speed: Double, _ amp: Double, _ w: Double, _ t: Double) -> Double {
        let u: Double = x / w * Double.pi * k
        let a: Double = sin(u + t * speed) * amp
        let b: Double = sin(u * 2.7 - t * speed * 1.6) * amp * 0.35
        return base + a + b
    }

    /// En ridå: böljande överkant och en mjukt varierande längd nedåt
    private static func curtain(_ base: Double, _ height: Double, _ k: Double, _ speed: Double, _ amp: Double, _ w: Double, _ t: Double) -> Path {
        var p = Path()
        let step: Double = 8
        var x: Double = -20
        p.move(to: CGPoint(x: x, y: edge(x, base, k, speed, amp, w, t)))
        while x <= w + 20 {
            p.addLine(to: CGPoint(x: x, y: edge(x, base, k, speed, amp, w, t)))
            x += step
        }
        x = w + 20
        while x >= -20 {
            let len: Double = height * (0.75 + 0.25 * sin(x / w * 9 + t * 0.4))
            p.addLine(to: CGPoint(x: x, y: edge(x, base, k, speed, amp, w, t) + len))
            x -= step
        }
        p.closeSubpath()
        return p
    }
}

/// Temats färgsken uppifrån i spelaren, så att spelaren känns som en del av temat
struct ThemeGlow: View {
    var body: some View {
        switch AppTheme.current {
        case .christmas:
            ZStack {
                RadialGradient(colors: [Color(red: 0.75, green: 0.10, blue: 0.14).opacity(0.55), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
                RadialGradient(colors: [Color(red: 0.10, green: 0.55, blue: 0.30).opacity(0.45), .clear], center: .topTrailing, startRadius: 0, endRadius: 380)
            }
        case .newyear:
            ZStack {
                RadialGradient(colors: [Color(red: 0.95, green: 0.78, blue: 0.40).opacity(0.40), .clear], center: .top, startRadius: 0, endRadius: 440)
                RadialGradient(colors: [Color(red: 0.45, green: 0.25, blue: 0.85).opacity(0.45), .clear], center: .topLeading, startRadius: 0, endRadius: 400)
            }
        case .goldenhour:
            LinearGradient(stops: [.init(color: Color(red: 1.0, green: 0.62, blue: 0.25).opacity(0.55), location: 0),
                                   .init(color: Color(red: 0.90, green: 0.32, blue: 0.42).opacity(0.35), location: 0.3),
                                   .init(color: .clear, location: 0.65)], startPoint: .top, endPoint: .bottom)
        case .aurora:
            LinearGradient(stops: [.init(color: Color(red: 0.10, green: 0.55, blue: 0.45).opacity(0.45), location: 0),
                                   .init(color: Color(red: 0.25, green: 0.20, blue: 0.55).opacity(0.25), location: 0.35),
                                   .init(color: .clear, location: 0.7)], startPoint: .top, endPoint: .bottom)
        default:
            EmptyView()
        }
    }
}

/// Bara temats rörliga dekor, utan bakgrundsfärg (används i spelaren)
struct ThemeDecor: View {
    var body: some View {
        switch AppTheme.current {
        case .christmas: ZStack { FallingSnow(); ChristmasLights() }
        case .newyear: ZStack { TwinklingStars(); Fireworks() }
        case .goldenhour: SunHaze()
        case .aurora: AuroraGlow()
        default: EmptyView()
        }
    }
}

/// Julbelysning: en ljusslinga som hänger i bågar överst, lamporna lyser och skiftar sakta
struct ChristmasLights: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let colors: [Color] = [Color(red: 1.0, green: 0.27, blue: 0.27), Color(red: 1.0, green: 0.82, blue: 0.38),
                                   Color(red: 0.30, green: 0.90, blue: 0.48), Color(red: 0.40, green: 0.70, blue: 1.0)]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion)) { ctx in
            Canvas { g, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let w = Double(size.width)
                let spans = max(3, Int(w / 140))
                let seg = w / Double(spans)
                let y0 = 50.0, sag = 14.0
                var wire = Path()
                var bulbs: [(CGPoint, Int)] = []
                for i in 0..<spans {
                    let ax: Double = Double(i) * seg
                    let bx: Double = ax + seg
                    let cx: Double = ax + seg / 2
                    let cy: Double = y0 + sag * 2
                    wire.move(to: CGPoint(x: ax, y: y0))
                    wire.addQuadCurve(to: CGPoint(x: bx, y: y0), control: CGPoint(x: cx, y: cy))
                    for j in 1...5 {
                        let u: Double = Double(j) / 6
                        let v: Double = 1 - u
                        let x: Double = v * v * ax + 2 * v * u * cx + u * u * bx
                        let y: Double = v * v * y0 + 2 * v * u * cy + u * u * y0
                        bulbs.append((CGPoint(x: x, y: y), i * 5 + j))
                    }
                }
                g.stroke(wire, with: .color(Color(red: 0.08, green: 0.20, blue: 0.12).opacity(0.9)), lineWidth: 1.4)
                g.drawLayer { l in
                    l.addFilter(.blur(radius: 7))
                    for (p, i) in bulbs {
                        let on: Double = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 1.8 + Double(i) * 1.7))
                        l.fill(Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 4, width: 18, height: 22)), with: .color(colors[i % 4].opacity(0.75 * on)))
                    }
                }
                for (p, i) in bulbs {
                    let on: Double = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 1.8 + Double(i) * 1.7))
                    g.fill(Path(roundedRect: CGRect(x: p.x - 1.6, y: p.y - 1, width: 3.2, height: 3), cornerRadius: 0.8), with: .color(Color(white: 0.25)))
                    g.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y + 1.5, width: 6, height: 8.5)), with: .color(colors[i % 4].opacity(0.55 + 0.45 * on)))
                    g.fill(Path(ellipseIn: CGRect(x: p.x - 1.4, y: p.y + 2.8, width: 1.8, height: 3)), with: .color(.white.opacity(0.6 * on)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Fyrverkerier: små raketer som slår ut i gnistor här och där högst upp, då och då
struct Fireworks: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let palette: [Color] = [Color(red: 1.0, green: 0.84, blue: 0.45), Color(red: 1.0, green: 0.45, blue: 0.55),
                                    Color(red: 0.55, green: 0.70, blue: 1.0), Color(red: 0.75, green: 0.55, blue: 1.0), .white]

    private func rnd(_ a: Double, _ b: Double) -> Double {
        (sin(a * 12.9898 + b * 78.233) * 43758.5453).truncatingRemainder(dividingBy: 1).magnitude
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { ctx in
            Canvas { g, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let w = Double(size.width)
                for slot in 0..<5 {
                    let period = 2.6 + Double(slot) * 0.7
                    let tt = t + Double(slot) * 1.3
                    let cycle = floor(tt / period)
                    let local = tt - cycle * period
                    let life = 2.3
                    guard local < life else { continue }
                    let k = local / life
                    let cx: Double = (0.12 + 0.76 * rnd(Double(slot), cycle)) * w
                    let hh: Double = Double(size.height) * 0.22
                    let cy: Double = 70 + rnd(cycle, Double(slot) + 3) * hh
                    let grow: Double = 1 - pow(1 - k, 3)
                    let radius: Double = (60 + rnd(cycle, Double(slot) + 7) * 55) * grow
                    let color = palette[Int(rnd(cycle + 2, Double(slot)) * 5) % 5]
                    let alpha = pow(1 - k, 1.4)
                    let n = 26
                    g.drawLayer { l in
                        l.addFilter(.blur(radius: 10))
                        l.fill(Path(ellipseIn: CGRect(x: cx - radius * 0.7, y: cy - radius * 0.7, width: radius * 1.4, height: radius * 1.4)),
                               with: .color(color.opacity(0.18 * alpha)))
                    }
                    for i in 0..<n {
                        let ang: Double = Double(i) / Double(n) * 2 * Double.pi + rnd(Double(i), cycle) * 0.2
                        let fall: Double = k * k * 18
                        let dx: Double = cos(ang) * radius
                        let dy: Double = sin(ang) * radius
                        let p1 = CGPoint(x: cx + dx, y: cy + dy + fall)
                        let p0 = CGPoint(x: cx + dx * 0.72, y: cy + dy * 0.72 + fall * 0.7)
                        var trail = Path(); trail.move(to: p0); trail.addLine(to: p1)
                        g.stroke(trail, with: .color(color.opacity(0.45 * alpha)), lineWidth: 1)
                        let twinkle = 0.6 + 0.4 * sin(t * 30 + Double(i))
                        g.fill(Path(ellipseIn: CGRect(x: p1.x - 1.3, y: p1.y - 1.3, width: 2.6, height: 2.6)), with: .color(color.opacity(alpha * twinkle)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Golden hour: en låg sol med mjukt sken och dis som driver sakta förbi
struct SunHaze: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { ctx in
            Canvas { g, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let w = Double(size.width)
                let sun = CGPoint(x: w * 0.8, y: 122 + sin(t * 0.1) * 3)
                let pulse = 1 + 0.04 * sin(t * 0.7)
                g.drawLayer { l in
                    l.addFilter(.blur(radius: 40))
                    let r = 120 * pulse
                    l.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: r * 2, height: r * 2)), with: .color(Color(red: 1.0, green: 0.70, blue: 0.35).opacity(0.45)))
                }
                g.drawLayer { l in
                    l.addFilter(.blur(radius: 6))
                    l.fill(Path(ellipseIn: CGRect(x: sun.x - 28, y: sun.y - 28, width: 56, height: 56)), with: .color(Color(red: 1.0, green: 0.88, blue: 0.62).opacity(0.85)))
                }
                g.fill(Path(ellipseIn: CGRect(x: sun.x - 21, y: sun.y - 21, width: 42, height: 42)),
                       with: .radialGradient(Gradient(colors: [Color(red: 1.0, green: 0.97, blue: 0.85), Color(red: 1.0, green: 0.80, blue: 0.48)]),
                                             center: sun, startRadius: 0, endRadius: 21))
                // Dis: tunna, ljusa band som driver förbi framför solen
                g.drawLayer { l in
                    l.addFilter(.blur(radius: 14))
                    for i in 0..<4 {
                        let y = 70 + Double(i) * 46
                        let speed: Double = 6 + Double(i) * 3
                        let x: Double = (t * speed + Double(i) * 140).truncatingRemainder(dividingBy: w + 400) - 300
                        l.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 360, height: 16)),
                               with: .color(Color(red: 1.0, green: 0.78, blue: 0.62).opacity(0.22 - Double(i) * 0.04)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
