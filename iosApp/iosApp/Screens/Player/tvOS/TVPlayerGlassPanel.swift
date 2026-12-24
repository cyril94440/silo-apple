#if os(tvOS)
import SwiftUI

extension View {
    /// The chrome of every panel and dialog the Apple TV player draws over
    /// the picture: player glass in a 28pt rounded rectangle, a hairline
    /// edge, and a drop shadow that lifts it off a black frame. Low-power
    /// TVs get the flat translucent fill `siloPlayerGlass` falls back to.
    /// `isDialog` is the stronger edge and shadow of a modal over the HUD.
    @ViewBuilder
    func tvPlayerGlassPanel(isDialog: Bool = true) -> some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        let edge = shape.stroke(Color.white.opacity(isDialog ? 0.18 : 0.14), lineWidth: 1)
        let shadow = Color.black.opacity(isDialog ? 0.6 : 0.5)
        let radius: CGFloat = isDialog ? 26 : 20
        let y: CGFloat = isDialog ? 14 : 10
        if DevicePower.isLowPowerAppleTV {
            // The fill casts the shadow, not the finished panel: that one is
            // blurred again, content and all, over every video frame.
            background {
                shape.fill(Color.siloPlayerGlassFill)
                    .shadow(color: shadow, radius: radius, y: y)
            }
            .overlay(edge)
        } else {
            siloPlayerGlass(in: shape)
                .overlay(edge)
                .shadow(color: shadow, radius: radius, y: y)
        }
    }
}
#endif
