#if os(tvOS)
import SwiftUI

/// Artwork blurred into a soft backdrop that fills the space it is offered.
///
/// `.blur` on a full-screen picture filters it again in every frame drawn over
/// it, which an older Apple TV 4K can't keep up with. This blurs the picture
/// once at a quarter of its size, too soft to tell apart, and enlarges it.
struct TVBlurredArtwork<Artwork: View>: View {
    let radius: CGFloat
    @ViewBuilder let artwork: Artwork

    private static var scale: CGFloat { 4 }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            Color.clear
                .frame(width: size.width / Self.scale, height: size.height / Self.scale)
                .overlay { artwork }
                .clipped()
                .blur(radius: radius / Self.scale)
                .drawingGroup()
                .scaleEffect(Self.scale, anchor: .topLeading)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
    }
}
#endif
