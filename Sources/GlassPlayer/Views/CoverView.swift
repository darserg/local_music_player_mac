import SwiftUI

/// Square cover that fills the free space between the title and the transport,
/// centred, with a margin on every side. Content layer (no glass).
struct CoverView: View {
    @Environment(Player.self) private var player

    private let radius: CGFloat = 22

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)          // the largest square that fits
            .overlay {
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(.white.opacity(0.12))
                    Image(systemName: "music.note")
                        .font(.system(size: 48))
                        .foregroundStyle(.white.opacity(0.55))
                    if let art = player.artwork {
                        Image(nsImage: art)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                            .id(ObjectIdentifier(art))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
            .padding(20)                                  // margins on each side
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
    }
}
