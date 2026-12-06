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
    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg
            RadialGradient(colors: [Color(red: 0.10, green: 0.20, blue: 0.46).opacity(0.55), .clear],
                           center: .topLeading, startRadius: 10, endRadius: 520)
            RadialGradient(colors: [Theme.accent.opacity(0.10), .clear],
                           center: .topTrailing, startRadius: 10, endRadius: 360)
        }
        .ignoresSafeArea()
    }
}
