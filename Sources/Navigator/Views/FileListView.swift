import AppKit
import SwiftUI

/// The "Details" view: a sortable table of the current folder.
struct FileListView: View {
    @ObservedObject var tab: BrowserTab
    let openInNewTab: (URL) -> Void

    @EnvironmentObject private var favorites: Favorites
    @ObservedObject private var clipboard = FileClipboard.shared
    @FocusState private var isFocused: Bool
    @State private var properties: PropertiesTarget?

    private static let f2 = KeyEquivalent(Character(UnicodeScalar(UInt16(NSF2FunctionKey))!))

    var body: some View {
        Table(tab.displayedItems, selection: $tab.selection, sortOrder: $tab.sortOrder) {
            TableColumn("Name", value: \.name) { item in
                HStack(spacing: 6) {
                    FileIcon(url: item.url)
                    if tab.renamingURL?.path == item.url.path {
                        RenameField(item: item) { tab.commitRename(item.url, to: $0) }
                    } else {
                        Text(item.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .opacity(item.isHidden || clipboard.isCut(item.url) ? 0.55 : 1)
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
        // While a name is being edited, these keys belong to the text field.
        .onKeyPress(.return) {
            guard tab.renamingURL == nil else { return .ignored }
            open(tab.selection)
            return .handled
        }
        .onKeyPress(Self.f2) {
            guard tab.renamingURL == nil, tab.selection.count == 1, let url = tab.selection.first else { return .ignored }
            tab.beginRename(url)
            return .handled
        }
        // Delete (forward delete) or ⌘⌫ moves the selection to the Trash.
        .onKeyPress(keys: [.delete, .deleteForward]) { press in
            guard tab.renamingURL == nil, !tab.selection.isEmpty else { return .ignored }
            if press.key == .delete && !press.modifiers.contains(.command) { return .ignored }
            tab.moveToTrash(Array(tab.selection))
            return .handled
        }
        // Hand the keyboard back to the list when a rename ends.
        .onChange(of: tab.renamingURL) { _, renaming in
            if renaming == nil { isFocused = true }
        }
        .sheet(item: $properties) { PropertiesView(target: $0) }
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
        let canPaste = !clipboard.fileURLs.isEmpty
        if urls.isEmpty {
            Menu("New") {
                Button("Folder") { tab.newFolder() }
                Button("Text Document") { tab.newTextDocument() }
            }
            Button("Paste") { tab.paste() }
                .disabled(!canPaste)
            Button("Refresh") { tab.reload() }
            Divider()
            Button(tab.showHidden ? "Hide Hidden Files" : "Show Hidden Files") { tab.showHidden.toggle() }
            Button("Open in Terminal") { NSWorkspace.shared.openInTerminal([tab.url]) }
            if NSWorkspace.shared.isVSCodeInstalled {
                Button("Open in VS Code") { NSWorkspace.shared.openInVSCode([tab.url]) }
            }
            Divider()
            Button("Properties") { properties = PropertiesTarget(urls: [tab.url]) }
        } else {
            let items = selectedItems(urls)
            let targets = items.map(\.url)
            let onlyFolder = items.count == 1 && items[0].isFolder ? items[0] : nil

            Button("Open") { open(urls) }
            if items.contains(where: \.isFolder) {
                Button("Open in New Tab") { items.filter(\.isFolder).forEach { openInNewTab($0.url) } }
            }
            if !items.contains(where: \.isFolder) {
                OpenWithMenu(files: targets)
            }
            if items.allSatisfy(\.isFolder) {
                Button("Open in Terminal") { NSWorkspace.shared.openInTerminal(targets) }
                if NSWorkspace.shared.isVSCodeInstalled {
                    Button("Open in VS Code") { NSWorkspace.shared.openInVSCode(targets) }
                }
            }
            Divider()
            Button("Cut") { tab.cut(targets) }
            Button("Copy") { tab.copy(targets) }
            if let onlyFolder {
                Button("Paste into Folder") { tab.paste(into: onlyFolder.url) }
                    .disabled(!canPaste)
            }
            Button("Copy Path") { copyPaths(targets) }
            Divider()
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(targets) }
            Button("Compress to ZIP File") { tab.compress(targets) }
            if let onlyFolder {
                if favorites.isPinned(onlyFolder.url) {
                    Button("Unpin from Quick access") { favorites.unpin(onlyFolder.url) }
                } else {
                    Button("Pin to Quick access") { favorites.pin(onlyFolder.url) }
                }
            }
            Divider()
            if items.count == 1 {
                Button("Rename") { tab.beginRename(targets[0]) }
            }
            Button("Move to Trash") { tab.moveToTrash(targets) }
            Divider()
            Button("Properties") { properties = PropertiesTarget(urls: targets) }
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

    private func copyPaths(_ urls: [URL]) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    }

    static func formatSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

/// The inline name editor shown in the list while renaming.
private struct RenameField: View {
    let item: FileItem
    /// Called once with the new name, or nil if the rename was cancelled.
    let finish: (String?) -> Void

    @State private var text: String
    @FocusState private var isFocused: Bool

    init(item: FileItem, finish: @escaping (String?) -> Void) {
        self.item = item
        self.finish = finish
        _text = State(initialValue: item.name)
    }

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .foregroundStyle(Color(nsColor: .textColor))
            .padding(.horizontal, 3)
            .background(Color(nsColor: .textBackgroundColor))
            .overlay(Rectangle().strokeBorder(Color.accentColor))
            .focused($isFocused)
            .onAppear {
                isFocused = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { selectNameWithoutExtension() }
            }
            .onSubmit { finish(text) }
            .onExitCommand { finish(nil) }
            // Clicking away keeps the new name, like Explorer.
            .onChange(of: isFocused) { _, focused in
                if !focused { finish(text) }
            }
    }

    /// Like Explorer, start with the name selected but not the extension.
    private func selectNameWithoutExtension() {
        guard !item.isFolder, let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
        let stem = (item.name as NSString).deletingPathExtension
        guard !stem.isEmpty, stem != item.name else { return }
        editor.setSelectedRange(NSRange(location: 0, length: (stem as NSString).length))
    }
}

extension NSWorkspace {
    private static let terminalID = "com.apple.Terminal"
    private static let vsCodeID = "com.microsoft.VSCode"

    var isVSCodeInstalled: Bool {
        urlForApplication(withBundleIdentifier: Self.vsCodeID) != nil
    }

    /// Opens a Terminal window at each of the given folders.
    func openInTerminal(_ folders: [URL]) {
        open(folders, withBundleIdentifier: Self.terminalID)
    }

    /// Opens a VS Code window for each of the given folders.
    func openInVSCode(_ folders: [URL]) {
        open(folders, withBundleIdentifier: Self.vsCodeID)
    }

    private func open(_ urls: [URL], withBundleIdentifier id: String) {
        guard let app = urlForApplication(withBundleIdentifier: id) else { return }
        open(urls, withApplicationAt: app, configuration: OpenConfiguration())
    }
}
