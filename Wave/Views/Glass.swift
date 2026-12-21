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
