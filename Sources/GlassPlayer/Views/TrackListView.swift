import SwiftUI

/// Two-column track list straight on the backdrop (content layer). Click to play.
/// The search field in the top bar filters it.
struct TrackListView: View {
    @Environment(Player.self) private var player

    var body: some View {
        Group {
            if player.tracks.isEmpty {
                Text("Drop music files or folders here, or press ⌘O")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 28), GridItem(.flexible())],
                        alignment: .leading,
                        spacing: 2
                    ) {
                        ForEach(player.visibleTracks, id: \.track.id) { row in
                            TrackRow(index: row.index, track: row.track, isCurrent: player.currentIndex == row.index)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .frame(height: 118, alignment: .top)
    }
}

private struct TrackRow: View {
    @Environment(Player.self) private var player
    let index: Int
    let track: Track
    let isCurrent: Bool

    var body: some View {
        Button {
            player.play(index: index)
        } label: {
            HStack(spacing: 12) {
                Group {
                    if isCurrent {
                        Image(systemName: "speaker.wave.2.fill")
                    } else {
                        Text("\(index + 1)")
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 20, alignment: .leading)

                Text(track.name)
                    .font(.system(size: 14, weight: isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? Color.white : Color.white.opacity(0.78))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
