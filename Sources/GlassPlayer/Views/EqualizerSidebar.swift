import SwiftUI

/// The equalizer, shown only on request (button, `E`, or ⌘E).
/// One glass panel; everything inside it uses plain fills (never glass on glass).
struct EqualizerSidebar: View {
    @Environment(Player.self) private var player
    @FocusState private var nameFocused: Bool

    private let radius: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Equalizer")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Button { player.toggleEqualizer() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.14), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close equalizer")
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                ForEach(EQPreset.all) { preset in chip(preset, custom: false) }
                ForEach(player.customPresets) { preset in chip(preset, custom: true) }
            }

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(0..<10, id: \.self) { band in
                    BandBar(
                        label: EQ.labels[band],
                        gain: Binding(
                            get: { player.gains[band] },
                            set: { player.setGain(band: band, db: $0) }
                        )
                    )
                }
            }
            .frame(maxHeight: .infinity)

            if player.isNamingPreset {
                HStack(spacing: 6) {
                    TextField("Preset name", text: Binding(get: { player.presetName }, set: { player.presetName = $0 }))
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($nameFocused)
                        .onAppear { nameFocused = true }
                        .onSubmit { player.saveCurrentAsPreset() }
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(.white.opacity(0.14), in: .capsule)
                    smallRound("checkmark", label: "Save preset") { player.saveCurrentAsPreset() }
                    smallRound("xmark", label: "Cancel") { player.cancelSavingPreset() }
                }
            } else {
                Button { player.beginSavingPreset() } label: {
                    Label("Save as preset", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(.white.opacity(0.22), in: .capsule)
                }
                .buttonStyle(.plain)
                .help("Save the current bars as your own preset")
            }

            Text("Double-click a bar to reset it. Right-click a saved preset to delete it.")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxHeight: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: radius))
    }
}

extension EqualizerSidebar {
    /// Preset chip. User presets get a context menu entry to delete them.
    fileprivate func chip(_ preset: EQPreset, custom: Bool) -> some View {
        Button { player.apply(preset) } label: {
            Label(preset.name, systemImage: preset.symbol)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(.white.opacity(0.14), in: .capsule)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if custom {
                Button("Delete \"\(preset.name)\"", role: .destructive) { player.deleteCustomPreset(preset) }
            }
        }
        .help(custom ? "Right-click to delete" : preset.name)
    }

    fileprivate func smallRound(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 30, height: 30)
                .background(.white.opacity(0.14), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// 24 segments = 1 dB per step, −12 … +12 dB.
private struct BandBar: View {
    let label: String
    @Binding var gain: Float

    private let segments = 24

    private var filled: Int {
        Int((((gain - EQ.range.lowerBound) / (EQ.range.upperBound - EQ.range.lowerBound)) * Float(segments)).rounded())
    }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                VStack(spacing: 2) {
                    ForEach((0..<segments).reversed(), id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(i < filled ? Color.white.opacity(0.95) : Color.white.opacity(0.14))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { drag in
                        let f = 1 - min(max(drag.location.y / geo.size.height, 0), 1)
                        let level = (f * Double(segments)).rounded()
                        let span = Double(EQ.range.upperBound - EQ.range.lowerBound)
                        gain = Float(level / Double(segments) * span) + EQ.range.lowerBound
                    }
                )
                .simultaneousGesture(TapGesture(count: 2).onEnded { gain = 0 })
            }
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) hertz")
        .accessibilityValue("\(Int(gain)) decibels")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: gain += 1
            case .decrement: gain -= 1
            @unknown default: break
            }
        }
    }
}
