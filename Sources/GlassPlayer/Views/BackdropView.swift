import SwiftUI
import AppKit

/// Content layer ground: the cover, enlarged and blurred, behind everything.
/// Without a cover it falls back to a colour wash.
struct BackdropView: View {
    let look: Look
    let artwork: NSImage?

    var body: some View {
        ZStack {
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.5, 0.5], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: look.mesh
            )

            if let artwork {
                GeometryReader { geo in
                    Image(nsImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(1.25)                    // hides the soft edge the blur leaves
                        .blur(radius: 26, opaque: true)
                        .saturation(1.15)
                        .clipped()
                }
                .id(ObjectIdentifier(artwork))
                .transition(.opacity)
            }

            // Darkens the picture so white text stays readable, most at the bottom (track list).
            LinearGradient(
                colors: [.black.opacity(0.22), .black.opacity(0.12), .black.opacity(0.6)],
                startPoint: .top, endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}
