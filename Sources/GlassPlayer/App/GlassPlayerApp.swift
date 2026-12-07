import SwiftUI
import AppKit

@main
struct GlassPlayerApp: App {
    // A plain `let`: an App struct is created once, and avoiding @State keeps the
    // project buildable with the Command Line Tools alone.
    private let player = Player()

    init() {
        // Lets `swift run` show a normal window and Dock icon.
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        // A single window: files opened from Finder or the Dock go to it.
        Window("Glass Player", id: "main") {
            RootView()
                .environment(player)
                .frame(minWidth: 780, minHeight: 520)
                .onOpenURL { player.add(urls: [$0]) }
                .onAppear { NSApp.activate(ignoringOtherApps: true) }
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)   // drag the window by its background
        .defaultSize(width: 920, height: 600)
        .commands { PlayerCommands(player: player) }
    }
}
