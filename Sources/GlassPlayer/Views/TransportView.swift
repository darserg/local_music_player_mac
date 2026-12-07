import SwiftUI

/// Previous / play / next spread across the width, with a thin progress line below.
/// The three buttons are glass; play/pause is the one prominent control.
struct TransportView: View {
    @Environment(Player.self) private var player

    var body: some View {
        VStack(spacing: 10) {
            GlassEffectContainer(spacing: 20) {
                HStack {
                    Button { player.previous() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 13))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Previous")

                    Spacer()

                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 20))
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    .tint(player.look.accent)
                    .accessibilityLabel(player.isPlaying ? "Pause" : "Play")

                    Spacer()

                    Button { player.next() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Next")
                }
            }

            ProgressLine()
        }
    }
}

/// Thin line with scrubbing. Content layer.
private struct ProgressLine: View {
    @Environment(Player.self) private var player

    var body: some View {
        let fraction = player.scrubFraction ?? (player.duration > 0 ? player.position / player.duration : 0)

        VStack(spacing: 3) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.28)).frame(height: 3)
                    Capsule().fill(.white).frame(width: max(geo.size.width * fraction, 0), height: 3)
                    Circle().fill(.white).frame(width: 9, height: 9)
                        .offset(x: geo.size.width * fraction - 4.5)
                }
                .frame(maxHeight: .infinity)          // taller hit area than the line itself
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { player.scrubFraction = clamp($0.location.x / geo.size.width) }
                        .onEnded {
                            player.seek(to: clamp($0.location.x / geo.size.width) * player.duration)
                            player.scrubFraction = nil
                        }
                )
            }
            .frame(height: 16)
            .disabled(player.duration <= 0)

            HStack {
                Text(formatTime(fraction * player.duration))
                Spacer()
                Text(player.duration > 0 ? "-" + formatTime((1 - fraction) * player.duration) : "--:--")
            }
            .font(.system(size: 11).monospacedDigit())
            .foregroundStyle(.white.opacity(0.72))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(formatTime(player.position)) of \(formatTime(player.duration))")
    }

    private func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
}
