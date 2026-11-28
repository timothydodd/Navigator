import AppKit
import Foundation

/// A folder in the sidebar tree. Children load the first time it is expanded.
@MainActor
final class SidebarNode: ObservableObject, Identifiable {
    nonisolated let url: URL
    let name: String
    nonisolated var id: URL { url }

    @Published private(set) var children: [SidebarNode]?
    @Published var isExpanded = false {
        didSet { if isExpanded && children == nil { loadChildren() } }
    }

    init(url: URL, name: String? = nil) {
        self.url = url.standardizedFileURL
        self.name = name ?? url.displayName
    }

    /// False once we know the folder has no sub-folders.
    var mayHaveChildren: Bool { children.map { !$0.isEmpty } ?? true }

    private func loadChildren() {
        let url = self.url
        Task {
            let urls = await Task.detached(priority: .userInitiated) {
                DirectoryLoader.subfolders(of: url)
            }.value
            children = urls.map { SidebarNode(url: $0) }
        }
    }
}

/// Mounted volumes, kept up to date as drives come and go.
@MainActor
final class VolumesModel: ObservableObject {
    @Published private(set) var nodes: [SidebarNode] = []
    private var observers: [NSObjectProtocol] = []

    init() {
        reload()
        let center = NSWorkspace.shared.notificationCenter
        let names = [
            NSWorkspace.didMountNotification,
            NSWorkspace.didUnmountNotification,
            NSWorkspace.didRenameVolumeNotification,
        ]
        for name in names {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.reload() }
            })
        }
    }

    deinit {
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
    }

    func reload() {
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeLocalizedNameKey],
            options: [.skipHiddenVolumes]) ?? []
        let existing = Dictionary(uniqueKeysWithValues: nodes.map { ($0.url, $0) })
        nodes = urls.map { url in
            let url = url.standardizedFileURL
            if let node = existing[url] { return node }
            let name = (try? url.resourceValues(forKeys: [.volumeLocalizedNameKey]))?.volumeLocalizedName
            return SidebarNode(url: url, name: name)
        }
    }
}
