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
