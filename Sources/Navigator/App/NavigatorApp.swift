import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched via `swift run` (no .app bundle).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        // We draw our own tabs, so turn off macOS's automatic window tabbing.
        NSWindow.allowsAutomaticWindowTabbing = false
        #if DRYDOCK_UPDATES
        MainActor.assumeIsolated { DrydockUpdater.shared.start() }
        #endif
    }

    /// Quit when the last window is closed with the red X, so the app doesn't
    /// linger in the Dock with no window.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct NavigatorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var favorites = Favorites()

    var body: some Scene {
        // The optional value is a TabTransfer ID when a tab is dragged out into a new window.
        WindowGroup(for: UUID.self) { $transferID in
            ContentView(transferID: transferID)
                .environmentObject(favorites)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 740)
        .commands {
            NavigatorCommands()
            #if DRYDOCK_UPDATES
            DrydockUpdateCommands()
            #endif
        }

        Settings {
            SettingsView()
        }
    }
}
