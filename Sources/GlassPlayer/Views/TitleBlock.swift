import SwiftUI

/// Big title on the backdrop (content layer, no glass).
struct TitleBlock: View {
    @Environment(Player.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)

            Text(player.title)
                .font(.system(size: 42, weight: .bold))
                .tracking(-1)
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.55)
                .shadow(color: .black.opacity(0.25), radius: 12, y: 2)

            HStack(spacing: 0) {
                Text(player.subtitle)
                if !player.detail.isEmpty {
                    Text("   ·   ")
                    Text(player.detail)
                }
            }
            .font(.system(size: 14))
            .foregroundStyle(.white.opacity(0.85))
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var label: String {
        if let album = player.album, !album.isEmpty { return album }
        return player.currentIndex == nil ? "" : "Now playing"
    }
}
