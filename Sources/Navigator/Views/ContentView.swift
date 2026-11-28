import AppKit
import SwiftUI

/// One window: the tab strip on top, then the active tab's browser.
struct ContentView: View {
    @StateObject private var model: WindowModel
    /// Where to put this window, when it was created by dragging a tab out.
    private let initialFrame: NSRect?

    init(transferID: UUID? = nil) {
        let pending = TabTransfer.take(transferID)
        _model = StateObject(wrappedValue: pending.map { WindowModel(tab: $0.tab) } ?? WindowModel())
        initialFrame = pending?.frame
    }

    var body: some View {
        VStack(spacing: 0) {
            TabStrip(model: model)
                .zIndex(1) // so a dragged tab draws over the browser below
            BrowserView(model: model, tab: model.current)
        }
        .background(Theme.strip)
        .background(WindowFrameSetter(frame: initialFrame))
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 820, minHeight: 480)
        .focusedSceneObject(model)
    }
}

/// Moves the hosting window to a given frame once it appears (used for torn-off tabs).
private struct WindowFrameSetter: NSViewRepresentable {
    let frame: NSRect?

    func makeNSView(context: Context) -> NSView { FrameView(target: frame) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class FrameView: NSView {
        private var target: NSRect?

        init(target: NSRect?) {
            self.target = target
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, let target else { return }
            self.target = nil
            // Wait a turn so SwiftUI's own initial placement doesn't override ours.
            DispatchQueue.main.async {
                window.setFrame(window.constrainFrameRect(target, to: window.screen), display: true)
            }
        }
    }
}

enum SidebarLayout {
    static let widthKey = "sidebarWidth"
    static let defaultWidth: Double = 180
    static let range: ClosedRange<Double> = 130...420
}

/// Everything below the tab strip, for the active tab.
struct BrowserView: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var tab: BrowserTab

    /// Remembered between launches (and shared by all windows).
    @AppStorage(SidebarLayout.widthKey) private var sidebarWidth = SidebarLayout.defaultWidth

    var body: some View {
        VStack(spacing: 0) {
            NavigationBar(tab: tab)
            Divider()
            HStack(spacing: 0) {
                SidebarView(
                    currentURL: tab.url,
                    navigate: { tab.navigate(to: $0) },
                    openInNewTab: { model.newTab(at: $0) }
                )
                .frame(width: sidebarWidth)

                ResizeHandle(width: $sidebarWidth, range: SidebarLayout.range, defaultWidth: SidebarLayout.defaultWidth)

                FileListView(tab: tab, openInNewTab: { model.newTab(at: $0) })
                    .id(tab.id)
                    .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            StatusBar(tab: tab)
        }
        .background(Theme.chrome)
        .navigationTitle(tab.title)
    }
}
