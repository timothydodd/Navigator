import AppKit
import SwiftUI

/// Actions the sidebar rows need, passed down instead of the whole model.
struct SidebarContext {
    let currentURL: URL
    let navigate: (URL) -> Void
    let openInNewTab: (URL) -> Void
}

/// Left panel: Quick access (pinned folders) and a "This Mac" folder tree.
struct SidebarView: View {
    let currentURL: URL
    let navigate: (URL) -> Void
    let openInNewTab: (URL) -> Void

    @EnvironmentObject private var favorites: Favorites
    @StateObject private var volumes = VolumesModel()
    @StateObject private var homeNode = SidebarNode(url: StandardPlace.home.url)

    var body: some View {
        let context = SidebarContext(currentURL: currentURL, navigate: navigate, openInNewTab: openInNewTab)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                SectionHeader(title: "Quick access")
                ForEach(favorites.urls, id: \.self) { url in
                    SidebarRow(title: url.displayName, url: url, depth: 0, expanded: nil,
                               isQuickAccess: true, context: context)
                }

                Divider().padding(.vertical, 6).padding(.horizontal, 6)

                SectionHeader(title: "This Mac")
                SidebarTreeRow(node: homeNode, depth: 0, context: context)
                ForEach(volumes.nodes) { node in
                    SidebarTreeRow(node: node, depth: 0, context: context)
                }
            }
            .padding(8)
        }
        .background(Theme.content)
    }
}

private struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .padding(.bottom, 2)
    }
}

/// A tree node plus, when expanded, its children.
private struct SidebarTreeRow: View {
    @ObservedObject var node: SidebarNode
    let depth: Int
    let context: SidebarContext

    var body: some View {
        SidebarRow(
            title: node.name, url: node.url, depth: depth,
            expanded: node.mayHaveChildren ? $node.isExpanded : nil,
            isQuickAccess: false, context: context
        )
        if node.isExpanded, let children = node.children {
            ForEach(children) { child in
                SidebarTreeRow(node: child, depth: depth + 1, context: context)
            }
        }
    }
}

private struct SidebarRow: View {
    let title: String
    let url: URL
    let depth: Int
    /// nil = no disclosure chevron.
    let expanded: Binding<Bool>?
    let isQuickAccess: Bool
    let context: SidebarContext

    @EnvironmentObject private var favorites: Favorites
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 5) {
            Group {
                if let expanded {
                    Button { expanded.wrappedValue.toggle() } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(expanded.wrappedValue ? 90 : 0))
                            .frame(width: 14, height: 20)
                            .contentShape(Rectangle())
                    }
                    .chromeButtonStyle()
                    .accessibilityLabel(expanded.wrappedValue ? "Collapse" : "Expand")
                } else {
                    Color.clear
                }
            }
            .frame(width: 14)

            FileIcon(url: url)
            Text(title)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            if isQuickAccess {
                Image(systemName: "pin")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.leading, CGFloat(depth) * 14 + 2)
        .padding(.trailing, 6)
        .frame(height: 26)
        .highlight(selected: context.currentURL == url.standardizedFileURL, hovering: hovering)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { context.navigate(url) }
        .contextMenu {
            Button("Open in New Tab") { context.openInNewTab(url) }
            Button("Open in Terminal") { NSWorkspace.shared.openInTerminal([url]) }
            if NSWorkspace.shared.isVSCodeInstalled {
                Button("Open in VS Code") { NSWorkspace.shared.openInVSCode([url]) }
            }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Divider()
            if favorites.isPinned(url) {
                Button("Unpin from Quick access") { favorites.unpin(url) }
            } else {
                Button("Pin to Quick access") { favorites.pin(url) }
            }
        }
    }
}
