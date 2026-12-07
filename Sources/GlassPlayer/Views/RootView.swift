import SwiftUI
import AppKit

/// Two layers, as in Apple's Liquid Glass model:
///  - content layer: blurred cover backdrop, title, progress line, track list
///  - functional layer (glass): top-right buttons, transport, equalizer sidebar
///
/// ```text
/// ┌────────────────────────────────────────────────────────┐
/// │ ● ● ●                       (🔍) (🔈──) (EQ) (+)        │
/// │ Album                                         ┌───────┐ │
/// │ Track title (large)                           │ Equal-│ │
/// │ Artist  ·  FLAC · 3:51 · 12 tracks            │ izer  │ │  ← slides in on demand
/// │                                               │ ▮▮▮▮▮ │ │
/// │ (⏮)               ( ▶ )                (⏭)    │       │ │
/// │ ──────────●─────────────────────────────      │       │ │
/// │ 1 Track one              5 Track five         │       │ │
/// │ 2 Track two              6 Track six          └───────┘ │
/// └────────────────────────────────────────────────────────┘
/// ```
struct RootView: View {
    @Environment(Player.self) private var player
    @FocusState private var focused: Bool

    private let sidebarWidth: CGFloat = 300

    var body: some View {
        ZStack {
            BackdropView(look: player.look, artwork: player.artwork)

            VStack(spacing: 0) {
                TopBar()
                    .padding(.horizontal, 28)
                    .padding(.top, 14)

                VStack(alignment: .leading, spacing: 0) {
                    TitleBlock()
                        .padding(.top, 22)
                    CoverView()
                    TransportView()
                    TrackListView()
                        .padding(.top, 14)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
                // the content makes room for the sidebar instead of hiding behind it
                .padding(.trailing, player.showEqualizer ? sidebarWidth + 12 : 0)
            }

            if player.showEqualizer {
                EqualizerSidebar()
                    .frame(width: sidebarWidth)
                    .padding(.top, 58)
                    .padding(.trailing, 12)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            if player.isDropTargeted { DropOverlay() }
        }
        .preferredColorScheme(.dark)
        .dropDestination(for: URL.self) { urls, _ in
            player.add(urls: urls)
            return true
        } isTargeted: { player.isDropTargeted = $0 }
        // Plain-key shortcuts. They only fire while no text field has focus.
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        .onTapGesture {
            NSApp.keyWindow?.makeFirstResponder(nil)
            focused = true
        }
        .onKeyPress { press in
            guard press.modifiers.isEmpty else { return .ignored }
            switch press.key {
            case .space: player.togglePlay()
            case .rightArrow: player.seek(by: 5)
            case .leftArrow: player.seek(by: -5)
            case .upArrow: player.adjustVolume(0.05)
            case .downArrow: player.adjustVolume(-0.05)
            case .escape:
                guard player.hasOverlay else { return .ignored }
                player.closeOverlays()
            case KeyEquivalent("n"): player.next()
            case KeyEquivalent("p"): player.previous()
            case KeyEquivalent("e"): player.toggleEqualizer()
            default: return .ignored
            }
            return .handled
        }
    }
}

private struct DropOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
            Text("Drop music to play")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
