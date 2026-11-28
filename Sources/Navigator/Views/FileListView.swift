import AppKit
import SwiftUI

/// The "Details" view: a sortable table of the current folder.
struct FileListView: View {
    @ObservedObject var tab: BrowserTab
    let openInNewTab: (URL) -> Void

    @EnvironmentObject private var favorites: Favorites
    @FocusState private var isFocused: Bool

    var body: some View {
        Table(tab.displayedItems, selection: $tab.selection, sortOrder: $tab.sortOrder) {
            TableColumn("Name", value: \.name) { item in
                HStack(spacing: 6) {
                    FileIcon(url: item.url)
                    Text(item.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .opacity(item.isHidden ? 0.55 : 1)
            }
            .width(min: 180, ideal: 320)

            TableColumn("Date modified", value: \.sortModified) { item in
                Text(item.modified?.formatted(date: .numeric, time: .shortened) ?? "")
                    .foregroundStyle(.secondary)
            }
            .width(min: 110, ideal: 160)

            TableColumn("Type", value: \.kind) { item in
                Text(item.kind)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .width(min: 80, ideal: 150)

            TableColumn("Size", value: \.sortSize) { item in
                Text(item.size.map(Self.formatSize) ?? "")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 60, ideal: 90)
        }
        .contextMenu(forSelectionType: URL.self) { urls in
            menu(for: urls)
        } primaryAction: { urls in
            open(urls)
        }
        .onKeyPress(.return) {
            open(tab.selection)
            return .handled
        }
        // The list gets keyboard focus on launch and whenever a tab is shown
        // (this view is rebuilt per tab), so arrow keys work straight away.
        .focused($isFocused)
        .onAppear { DispatchQueue.main.async { isFocused = true } }
        .overlay { emptyState }
    }

    // MARK: Empty / error state

    @ViewBuilder
    private var emptyState: some View {
        if let error = tab.errorMessage {
            ContentUnavailableView {
                Label("Can't open this folder", systemImage: "lock")
            } description: {
                Text(error)
            } actions: {
                SettingsLink { Text("Set Up Permissions…") }
            }
        } else if tab.displayedItems.isEmpty && !tab.isLoading {
            if tab.filter.isEmpty {
                ContentUnavailableView("This folder is empty", systemImage: "folder")
            } else {
                ContentUnavailableView.search(text: tab.filter)
            }
        }
    }

    // MARK: Context menu

    @ViewBuilder
    private func menu(for urls: Set<URL>) -> some View {
        if urls.isEmpty {
            Button("New Folder") { createFolder() }
            Button("Refresh") { tab.reload() }
            Divider()
            Button(tab.showHidden ? "Hide Hidden Files" : "Show Hidden Files") { tab.showHidden.toggle() }
            Button("Open in Terminal") { openInTerminal(tab.url) }
        } else {
            let items = selectedItems(urls)
            Button("Open") { open(urls) }
            if items.contains(where: \.isFolder) {
                Button("Open in New Tab") { items.filter(\.isFolder).forEach { openInNewTab($0.url) } }
            }
            if !items.contains(where: \.isFolder) {
                OpenWithMenu(files: items.map(\.url))
            }
            Divider()
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(items.map(\.url)) }
            Button("Copy Path") { copyPaths(items.map(\.url)) }
            if items.count == 1, let folder = items.first, folder.isFolder {
                if favorites.isPinned(folder.url) {
                    Button("Unpin from Quick access") { favorites.unpin(folder.url) }
                } else {
                    Button("Pin to Quick access") { favorites.pin(folder.url) }
                }
            }
            Divider()
            Button("Move to Trash") { moveToTrash(items.map(\.url)) }
        }
    }

    // MARK: Actions

    private func selectedItems(_ urls: Set<URL>) -> [FileItem] {
        tab.displayedItems.filter { urls.contains($0.id) }
    }

    /// One folder: go into it. Otherwise open files in their apps and folders in new tabs.
    private func open(_ urls: Set<URL>) {
        let items = selectedItems(urls)
        if items.count == 1, let only = items.first, only.isFolder {
            tab.navigate(to: only.url)
            return
        }
        for item in items {
            if item.isFolder { openInNewTab(item.url) } else { NSWorkspace.shared.open(item.url) }
        }
    }

    private func createFolder() {
        let fm = FileManager.default
        var name = "New Folder"
        var counter = 2
        while fm.fileExists(atPath: tab.url.appendingPathComponent(name).path) {
            name = "New Folder (\(counter))"
            counter += 1
        }
        let url = tab.url.appendingPathComponent(name)
        do {
            try fm.createDirectory(at: url, withIntermediateDirectories: false)
            tab.selection = [url.standardizedFileURL]
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func moveToTrash(_ urls: [URL]) {
        for url in urls {
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            } catch {
                NSAlert(error: error).runModal()
                return
            }
        }
    }

    private func copyPaths(_ urls: [URL]) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    }

    private func openInTerminal(_ url: URL) {
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
        NSWorkspace.shared.open([url], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }

    static func formatSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
