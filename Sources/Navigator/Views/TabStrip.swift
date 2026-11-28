import AppKit
import SwiftUI

/// Explorer-style tabs drawn in the title bar.
struct TabStrip: View {
    @ObservedObject var model: WindowModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(model.tabs) { tab in
                TabButton(
                    tab: tab,
                    isSelected: tab.id == model.selectedTabID,
                    canTearOff: model.tabs.count > 1,
                    onSelect: { model.selectedTabID = tab.id },
                    onClose: { model.closeTab(tab.id) },
                    onTearOff: { tearOff(tab.id) }
                )
            }
            IconButton(systemImage: "plus", help: "New Tab (⌘T)") { model.newTab() }
                .padding(.bottom, 3)
            Spacer(minLength: 0)
        }
        .padding(.leading, 84) // room for the red/yellow/green window buttons
        .padding(.trailing, 8)
        .frame(height: 40, alignment: .bottom)
        .background(WindowDragArea())
    }

    /// Moves a tab into a new window, placed so the tab sits under the cursor.
    private func tearOff(_ id: UUID) {
        let sourceWindow = NSApp.keyWindow
        guard let tab = model.detachTab(id) else { return }
        let size = sourceWindow?.frame.size ?? NSSize(width: 1180, height: 740)
        let mouse = NSEvent.mouseLocation
        let origin = NSPoint(x: mouse.x - 140, y: mouse.y - size.height + 20)
        openWindow(value: TabTransfer.park(tab, frame: NSRect(origin: origin, size: size)))
    }
}

private struct TabButton: View {
    @ObservedObject var tab: BrowserTab
    let isSelected: Bool
    let canTearOff: Bool
    let onSelect: () -> Void
    let onClose: () -> Void
    let onTearOff: () -> Void

    /// How far the tab must be dragged up or down out of the strip to become a window.
    private static let tearOffDistance: CGFloat = 40

    @State private var hovering = false
    @State private var dragOffset: CGSize = .zero

    private var willTearOff: Bool {
        canTearOff && abs(dragOffset.height) > Self.tearOffDistance
    }

    var body: some View {
        HStack(spacing: 6) {
            FileIcon(url: tab.url)
            Text(tab.title)
                .lineLimit(1)
                .truncationMode(.tail)
                .fontWeight(isSelected ? .medium : .regular)
            Spacer(minLength: 0)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .chromeButtonStyle()
            .opacity(isSelected || hovering ? 1 : 0)
            .help("Close Tab (⌘W)")
            .accessibilityLabel("Close tab")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(minWidth: 70, maxWidth: 220)
        .frame(height: 34)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8)
                .fill(isSelected ? Theme.chrome : hovering ? Theme.hover : .clear)
        )
        .contentShape(Rectangle())
        .offset(dragOffset)
        .opacity(willTearOff ? 0.7 : 1)
        .zIndex(dragOffset == .zero ? 0 : 1)
        .onTapGesture(perform: onSelect)
        .gesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .global)
                .onChanged { value in
                    onSelect()
                    // A lone tab can only slide sideways; there's nothing to tear it away from.
                    dragOffset = canTearOff
                        ? value.translation
                        : CGSize(width: value.translation.width, height: 0)
                }
                .onEnded { _ in
                    if willTearOff {
                        dragOffset = .zero
                        onTearOff()
                    } else {
                        withAnimation(.snappy(duration: 0.2)) { dragOffset = .zero }
                    }
                }
        )
        .onHover { hovering = $0 }
        .help(tab.url.path)
    }
}

/// Lets the empty part of the tab strip drag the window (and double-click to zoom),
/// since the real title bar is hidden.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.performZoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}
