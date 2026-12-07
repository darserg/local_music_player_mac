import SwiftUI

/// Menu bar commands. Plain keys (Space, arrows, N, P) are handled in
/// `RootView`, so they never fire while the search field has focus.
struct PlayerCommands: Commands {
    let player: Player

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open Music…") { player.openPanel() }
                .keyboardShortcut("o")
        }

        CommandGroup(after: .textEditing) {
            Button("Find in Playlist") { player.toggleSearch() }
                .keyboardShortcut("f")
        }

        CommandMenu("Playback") {
            Button(player.isPlaying ? "Pause" : "Play") { player.togglePlay() }
            Divider()
            Button("Next Track") { player.next() }
                .keyboardShortcut(.rightArrow, modifiers: .command)
            Button("Previous Track") { player.previous() }
                .keyboardShortcut(.leftArrow, modifiers: .command)
            Divider()
            Button("Skip Forward 5 Seconds") { player.seek(by: 5) }
                .keyboardShortcut(.rightArrow, modifiers: .option)
            Button("Skip Back 5 Seconds") { player.seek(by: -5) }
                .keyboardShortcut(.leftArrow, modifiers: .option)
            Divider()
            Button("Volume Up") { player.adjustVolume(0.05) }
                .keyboardShortcut(.upArrow, modifiers: .command)
            Button("Volume Down") { player.adjustVolume(-0.05) }
                .keyboardShortcut(.downArrow, modifiers: .command)
            Divider()
            Button("Equalizer") { player.toggleEqualizer() }
                .keyboardShortcut("e")
            Button("Clear Playlist") { player.clear() }
        }
    }
}
