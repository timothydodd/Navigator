import AppKit

/// Hands a live tab (with its history and selection) from one window to a newly opened one.
/// SwiftUI windows can only be opened with a Codable value, so we pass an ID and park the
/// tab here until the new window's model picks it up.
@MainActor
enum TabTransfer {
    struct Pending {
        let tab: BrowserTab
        /// Where the new window should go, in screen coordinates.
        let frame: NSRect?
    }

    private static var pending: [UUID: Pending] = [:]

    static func park(_ tab: BrowserTab, frame: NSRect?) -> UUID {
        let id = UUID()
        pending[id] = Pending(tab: tab, frame: frame)
        return id
    }

    static func take(_ id: UUID?) -> Pending? {
        guard let id else { return nil }
        return pending.removeValue(forKey: id)
    }
}
