import AppKit
import Foundation

/// Checks for Full Disk Access and opens the matching System Settings pane.
/// macOS never lets an app grant this to itself; the user must switch it on.
@MainActor
final class DiskAccess: ObservableObject {
    @Published private(set) var hasFullDiskAccess = false

    init() { refresh() }

    func refresh() {
        hasFullDiskAccess = Self.probe()
    }

    /// Reading a TCC database file is only allowed with Full Disk Access.
    private static func probe() -> Bool {
        let candidates = [
            "/Library/Application Support/com.apple.TCC/TCC.db",
            NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db",
        ]
        for path in candidates {
            let fd = open(path, O_RDONLY)
            if fd >= 0 {
                close(fd)
                return true
            }
        }
        return false
    }

    /// True when running as Navigator.app. From Xcode or `swift run`, macOS
    /// gives the permissions to Xcode/Terminal instead.
    var isRunningAsApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    /// macOS 27.3 dropped the link to the Full Disk Access list, so there this opens Privacy & Security
    /// and the user picks Full Disk Access from it.
    static var canLinkToFullDiskAccess: Bool {
        if #available(macOS 27.3, *) { return false }
        return true
    }

    func openFullDiskAccessSettings() {
        let link = Self.canLinkToFullDiskAccess
            ? "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
            : "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
        NSWorkspace.shared.open(URL(string: link)!)
    }

    func openFilesAndFoldersSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")!
        NSWorkspace.shared.open(url)
    }

    func revealAppInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }
}
