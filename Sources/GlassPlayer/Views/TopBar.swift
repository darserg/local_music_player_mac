import SwiftUI

/// Top-right controls, all glass: search, volume, equalizer, add.
/// The left side stays empty for the traffic-light buttons.
struct TopBar: View {
    @Environment(Player.self) private var player
    @FocusState private var searchFocused: Bool

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Spacer()

                if player.isSearching {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                        TextField("Search", text: Binding(get: { player.query }, set: { player.query = $0 }))
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .focused($searchFocused)
                            .onAppear { searchFocused = true }
                    }
                    .padding(.horizontal, 12)
                    .frame(width: 190, height: 32)
                    .glassEffect(.regular, in: .capsule)
                    .transition(.opacity)
                }

                HStack(spacing: 6) {
                    Image(systemName: volumeSymbol)
                        .font(.system(size: 12))
                        .frame(width: 18)
                    Slider(value: Binding(get: { player.volume }, set: { player.setVolume($0) }), in: 0...1)
                        .controlSize(.small)
                        .frame(width: 70)
                        .accessibilityLabel("Volume")
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .glassEffect(.regular, in: .capsule)

                Menu {
                    Picker("Output", selection: Binding(
                        get: { player.selectedOutputUID ?? "" },
                        set: { player.selectOutput($0.isEmpty ? nil : $0) }
                    )) {
                        Text("System Default").tag("")
                        ForEach(player.outputs) { Text($0.name).tag($0.uid) }
                    }
                    .pickerStyle(.inline)
                    Divider()
                    Toggle("Hi-Fi: match sample rate to track", isOn: Binding(
                        get: { player.matchesSampleRate },
                        set: { player.setMatchSampleRate($0) }
                    ))
                } label: { symbol("airplayaudio") }
                    .menuIndicator(.hidden)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .help("Sound output")
                    .accessibilityLabel("Sound output")

                iconButton(player.isSearching ? "xmark" : "magnifyingglass",
                           label: player.isSearching ? "Close search" : "Search (⌘F)") {
                    player.toggleSearch()
                }

                // `.glass` and `.glassProminent` are different types, so branch on the whole button.
                if player.showEqualizer {
                    Button { player.toggleEqualizer() } label: { symbol("slider.vertical.3") }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                        .tint(player.look.accent)
                        .help("Hide equalizer (E)")
                        .accessibilityLabel("Hide equalizer")
                } else {
                    iconButton("slider.vertical.3", label: "Equalizer (E)") { player.toggleEqualizer() }
                }

                iconButton("plus", label: "Add music (⌘O)") { player.openPanel() }
            }
        }
    }

    private func iconButton(_ name: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { symbol(name) }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .help(label)
            .accessibilityLabel(label)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 32, height: 32)
    }

    private var volumeSymbol: String {
        switch player.volume {
        case 0: "speaker.fill"
        case ..<0.34: "speaker.wave.1.fill"
        case ..<0.67: "speaker.wave.2.fill"
        default: "speaker.wave.3.fill"
        }
    }
}
