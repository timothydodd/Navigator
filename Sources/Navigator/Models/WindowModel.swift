import AppKit
import SwiftUI

/// The tabs open in one window.
@MainActor
final class WindowModel: ObservableObject {
    @Published private(set) var tabs: [BrowserTab]
    @Published var selectedTabID: UUID

    init(url: URL = StandardPlace.home.url) {
        let first = BrowserTab(url: url)
        tabs = [first]
        selectedTabID = first.id
    }

    /// A window that starts with an existing tab (one dragged out of another window).
    init(tab: BrowserTab) {
        tabs = [tab]
        selectedTabID = tab.id
    }

    /// Removes a tab so it can move to another window. Returns nil if it's the only tab,
    /// since moving it would just leave an empty window behind.
    func detachTab(_ id: UUID) -> BrowserTab? {
        guard tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == id }) else { return nil }
        let tab = tabs.remove(at: index)
        if id == selectedTabID {
            selectedTabID = tabs[min(index, tabs.count - 1)].id
        }
        return tab
    }

    var current: BrowserTab {
        tabs.first { $0.id == selectedTabID } ?? tabs[0]
    }

    func newTab(at url: URL? = nil, select: Bool = true) {
        let tab = BrowserTab(url: url ?? StandardPlace.home.url)
        let index = tabs.firstIndex { $0.id == selectedTabID }.map { $0 + 1 } ?? tabs.endIndex
        tabs.insert(tab, at: index)
        if select { selectedTabID = tab.id }
    }

    func closeCurrentTab() { closeTab(selectedTabID) }

    func closeTab(_ id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        if tabs.count == 1 {
            NSApp.keyWindow?.performClose(nil)
            return
        }
        tabs.remove(at: index)
        if id == selectedTabID {
            selectedTabID = tabs[min(index, tabs.count - 1)].id
        }
    }

    func selectNextTab() { shiftSelection(by: 1) }
    func selectPreviousTab() { shiftSelection(by: -1) }

    private func shiftSelection(by delta: Int) {
        guard let index = tabs.firstIndex(where: { $0.id == selectedTabID }) else { return }
        let next = (index + delta + tabs.count) % tabs.count
        selectedTabID = tabs[next].id
    }
}
