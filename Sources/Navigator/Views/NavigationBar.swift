import AppKit
import SwiftUI

/// Back / forward / up / refresh, the address bar and the search box.
struct NavigationBar: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        HStack(spacing: 4) {
            IconButton(systemImage: "arrow.left", help: "Back (⌘[)", disabled: !tab.canGoBack) { tab.goBack() }
            IconButton(systemImage: "arrow.right", help: "Forward (⌘])", disabled: !tab.canGoForward) { tab.goForward() }
            IconButton(systemImage: "arrow.up", help: "Enclosing Folder (⌘↑)", disabled: !tab.canGoUp) { tab.goUp() }
            IconButton(systemImage: "arrow.clockwise", help: "Refresh (⌘R)") { tab.reload() }
                .padding(.trailing, 4)

            AddressBar(tab: tab)
                .frame(maxWidth: .infinity)

            SearchField(text: $tab.filter, prompt: "Search \(tab.title)")
                .frame(width: 230)
                .padding(.leading, 4)

            SettingsButton()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
    }
}

/// Breadcrumbs that turn into an editable path field when you click the empty area (or press ⌘L).
struct AddressBar: View {
    @ObservedObject var tab: BrowserTab
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if tab.isEditingPath {
                TextField("Folder path", text: $text)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit(commit)
                    .onExitCommand { tab.isEditingPath = false }
                    .onAppear {
                        text = tab.url.path
                        DispatchQueue.main.async { focused = true }
                    }
                    .onChange(of: focused) { _, isFocused in
                        if !isFocused { tab.isEditingPath = false }
                    }
            } else {
                breadcrumbs
            }
        }
        .fieldBox()
    }

    private var breadcrumbs: some View {
        HStack(spacing: 0) {
            // Clicking the folder icon or any empty part of the bar switches to typing a path.
            FileIcon(url: tab.url)
                .padding(.trailing, 4)
                .contentShape(Rectangle())
                .onTapGesture { tab.isEditingPath = true }
                .help("Edit path (⌘L)")

            // Crumbs take only the width they need; scroll only when the path is too long.
            ViewThatFits(in: .horizontal) {
                crumbRow
                ScrollView(.horizontal, showsIndicators: false) { crumbRow }
                    .defaultScrollAnchor(.trailing)
            }

            Color.clear
                .frame(minWidth: 24, maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { tab.isEditingPath = true }
                .help("Click to type a path (⌘L)")
        }
    }

    private var crumbRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(crumbs.enumerated()), id: \.element) { index, url in
                if index > 0 {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 1)
                }
                CrumbButton(title: url.displayName) { tab.navigate(to: url) }
            }
        }
        .fixedSize()
    }

    /// "/", "/Users", "/Users/you", … down to the current folder.
    private var crumbs: [URL] {
        var result: [URL] = []
        var url = tab.url
        while result.count < 64 {
            result.insert(url, at: 0)
            if url.isRoot { break }
            url = url.deletingLastPathComponent().standardizedFileURL
        }
        return result
    }

    private func commit() {
        let path = (text.trimmingCharacters(in: .whitespaces) as NSString).expandingTildeInPath
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
            NSSound.beep()
            return
        }
        let url = URL(fileURLWithPath: path)
        if isDirectory.boolValue {
            tab.navigate(to: url)
        } else {
            tab.navigate(to: url.deletingLastPathComponent(), selecting: url)
        }
        tab.isEditingPath = false
    }
}

private struct CrumbButton: View {
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .lineLimit(1)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .highlight(selected: false, hovering: hovering, cornerRadius: 4)
        }
        .chromeButtonStyle()
        .onHover { hovering = $0 }
    }
}

struct SearchField: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .chromeButtonStyle()
                .accessibilityLabel("Clear search")
            }
        }
        .fieldBox()
    }
}
