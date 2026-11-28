import AppKit
import SwiftUI

/// Shared colours and styles, so every view looks consistent.
enum Theme {
    /// Title bar / tab strip.
    static let strip = Color(nsColor: .underPageBackgroundColor)
    /// Selected tab, navigation row and status bar.
    static let chrome = Color(nsColor: .windowBackgroundColor)
    /// Sidebar, file list and text fields.
    static let content = Color(nsColor: .controlBackgroundColor)
    static let border = Color.primary.opacity(0.12)
    static let hover = Color.primary.opacity(0.06)
    static let selection = Color.accentColor.opacity(0.22)

    static let cornerRadius: CGFloat = 6
    static let controlHeight: CGFloat = 28
}

extension View {
    /// Rounded text-field look used by the address bar and search box.
    func fieldBox() -> some View {
        padding(.horizontal, 8)
            .frame(height: Theme.controlHeight)
            .background(RoundedRectangle(cornerRadius: Theme.cornerRadius).fill(Theme.content))
            .overlay(RoundedRectangle(cornerRadius: Theme.cornerRadius).strokeBorder(Theme.border))
    }

    /// Plain button for window chrome (tabs, toolbar, sidebar). Like Explorer, these
    /// never take keyboard focus, so focus stays on the file list.
    func chromeButtonStyle() -> some View {
        buttonStyle(.plain).focusable(false)
    }

    /// Background for rows and tabs: selected, hovered or clear.
    func highlight(selected: Bool, hovering: Bool, cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(selected ? Theme.selection : hovering ? Theme.hover : .clear)
        )
    }
}

/// Small icon-only button with a hover background (back, forward, +, …).
struct IconButton: View {
    let systemImage: String
    let help: String
    var disabled = false
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            IconLabel(systemImage: systemImage, hovering: hovering && !disabled)
        }
        .chromeButtonStyle()
        .foregroundStyle(disabled ? .tertiary : .primary)
        .disabled(disabled)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// The look of an `IconButton`, reusable inside other button types (e.g. `SettingsLink`).
struct IconLabel: View {
    let systemImage: String
    let hovering: Bool

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 13, weight: .medium))
            .frame(width: Theme.controlHeight, height: Theme.controlHeight)
            .highlight(selected: false, hovering: hovering)
            .contentShape(Rectangle())
    }
}

/// Gear button that opens the Settings window.
struct SettingsButton: View {
    @State private var hovering = false

    var body: some View {
        SettingsLink {
            IconLabel(systemImage: "gearshape", hovering: hovering)
        }
        .chromeButtonStyle()
        .onHover { hovering = $0 }
        .help("Settings (⌘,)")
        .accessibilityLabel("Settings")
    }
}

/// A thin divider you can drag to resize the panel on its left. Double-click resets it.
struct ResizeHandle: View {
    @Binding var width: Double
    let range: ClosedRange<Double>
    let defaultWidth: Double

    @State private var startWidth: Double?
    @State private var hovering = false

    var body: some View {
        Rectangle()
            .fill(Theme.border)
            .frame(width: 1)
            .overlay {
                Color.clear
                    .frame(width: 9)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        guard inside != hovering else { return }
                        hovering = inside
                        if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .onChanged { value in
                                let start = startWidth ?? width
                                startWidth = start
                                width = min(max(start + value.translation.width, range.lowerBound), range.upperBound)
                            }
                            .onEnded { _ in startWidth = nil }
                    )
                    .onTapGesture(count: 2) { width = defaultWidth }
            }
            .onDisappear { if hovering { NSCursor.pop() } }
    }
}

/// Finder icon for a file or folder.
struct FileIcon: View {
    let url: URL
    var size: CGFloat = 16

    var body: some View {
        Image(nsImage: IconCache.icon(for: url))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

@MainActor
enum IconCache {
    private static let cache = NSCache<NSURL, NSImage>()

    static func icon(for url: URL) -> NSImage {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        cache.setObject(image, forKey: url as NSURL)
        return image
    }
}
