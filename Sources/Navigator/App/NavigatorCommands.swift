import AppKit
import SwiftUI

/// Menu bar commands. They act on whichever window is focused.
struct NavigatorCommands: Commands {
    @FocusedObject private var window: WindowModel?

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Tab") { window?.newTab() }
                .keyboardShortcut("t")
                .disabled(window == nil)

            // Placed before the system "Close" item so ⌘W closes a tab first.
            Button("Close Tab") {
                if let window { window.closeCurrentTab() } else { NSApp.keyWindow?.performClose(nil) }
            }
            .keyboardShortcut("w")

            Button("Close Window") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
        }

        CommandGroup(after: .toolbar) {
            Button("Refresh") { window?.current.reload() }
                .keyboardShortcut("r")
                .disabled(window == nil)
            Button("Toggle Hidden Files") { window?.current.showHidden.toggle() }
                .keyboardShortcut(".", modifiers: [.command, .shift])
                .disabled(window == nil)
            Divider()
        }

        CommandMenu("Go") {
            Button("Back") { window?.current.goBack() }
                .keyboardShortcut("[")
            Button("Forward") { window?.current.goForward() }
                .keyboardShortcut("]")
            Button("Enclosing Folder") { window?.current.goUp() }
                .keyboardShortcut(.upArrow)
            Divider()
            Button("Home") { go(.home) }
                .keyboardShortcut("h", modifiers: [.command, .shift])
            Button("Desktop") { go(.desktop) }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Downloads") { go(.downloads) }
                .keyboardShortcut("l", modifiers: [.command, .option])
            Button("Applications") { go(.applications) }
                .keyboardShortcut("a", modifiers: [.command, .shift])
            Divider()
            Button("Go to Folder…") { window?.current.isEditingPath = true }
                .keyboardShortcut("l")
            Divider()
            Button("Next Tab") { window?.selectNextTab() }
                .keyboardShortcut("]", modifiers: [.command, .shift])
            Button("Previous Tab") { window?.selectPreviousTab() }
                .keyboardShortcut("[", modifiers: [.command, .shift])
        }
    }

    private func go(_ place: StandardPlace) {
        window?.current.navigate(to: place.url)
    }
}
