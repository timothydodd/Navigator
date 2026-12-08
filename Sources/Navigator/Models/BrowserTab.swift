import Foundation
import SwiftUI

/// One tab: a current folder, its contents, selection and back/forward history.
@MainActor
final class BrowserTab: ObservableObject, Identifiable {
    let id = UUID()

    @Published private(set) var url: URL
    @Published private(set) var items: [FileItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var backStack: [URL] = []
    @Published private(set) var forwardStack: [URL] = []

    @Published var selection = Set<URL>()
    @Published var filter = ""
    @Published var isEditingPath = false
    /// The item whose name is being edited in the list, if any.
    @Published var renamingURL: URL?
    @Published var sortOrder: [KeyPathComparator<FileItem>] = [KeyPathComparator(\.name)] {
        didSet { resort() }
    }
    @Published var showHidden = false {
        didSet { reload() }
    }

    private var rawItems: [FileItem] = []
    /// Paths to select once the next load finishes.
    private var pendingSelection = Set<String>()
    private var loadTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private let watcher = DirectoryWatcher()
    private var watchedURL: URL?

    init(url: URL) {
        self.url = url.standardizedFileURL
        watcher.onChange = { [weak self] in
            Task { @MainActor in self?.scheduleRefresh() }
        }
        reload()
    }

    // MARK: Derived

    var title: String { url.displayName }
    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canGoUp: Bool { !url.isRoot }

    var displayedItems: [FileItem] {
        let query = filter.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    // MARK: Navigation

    func navigate(to newURL: URL, selecting: URL? = nil) {
        let target = newURL.standardizedFileURL
        guard target != url else {
            if let selecting { selection = [selecting.standardizedFileURL] }
            return
        }
        backStack.append(url)
        forwardStack.removeAll()
        show(target, selecting: selecting)
    }

    func goBack() {
        guard let previous = backStack.popLast() else { return }
        forwardStack.append(url)
        show(previous, selecting: url)
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(url)
        show(next, selecting: nil)
    }

    func goUp() {
        guard canGoUp else { return }
        navigate(to: url.deletingLastPathComponent(), selecting: url)
    }

    private func show(_ target: URL, selecting: URL?) {
        url = target
        selection = []
        filter = ""
        isEditingPath = false
        renamingURL = nil
        reload(selecting: selecting.map { [$0] } ?? [])
    }

    // MARK: Loading

    /// Reloads, then selects the given items (e.g. ones just created or renamed).
    func reload(selecting urls: [URL]) {
        pendingSelection = Set(urls.map(\.path))
        reload()
    }

    func reload() {
        loadTask?.cancel()
        let target = url
        let hidden = showHidden
        isLoading = true

        loadTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                DirectoryLoader.load(target, showHidden: hidden)
            }.value
            guard let self, !Task.isCancelled, target == self.url else { return }

            switch result {
            case .success(let list):
                self.rawItems = list
                self.errorMessage = nil
            case .failure(let error):
                self.rawItems = []
                self.errorMessage = error.localizedDescription
            }
            self.resort()
            self.isLoading = false

            let pending = Set(self.items.filter { self.pendingSelection.contains($0.url.path) }.map(\.id))
            if pending.isEmpty {
                self.selection.formIntersection(Set(self.items.map(\.id)))
            } else {
                self.selection = pending
            }
            self.pendingSelection = []
            if let renaming = self.renamingURL, !self.items.contains(where: { $0.url.path == renaming.path }) {
                self.renamingURL = nil
            }

            if self.watchedURL != target {
                self.watcher.watch(target)
                self.watchedURL = target
            }
        }
    }

    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            self?.reload()
        }
    }

    /// Sort with the table's sort order, keeping folders first (like Explorer).
    private func resort() {
        let sorted = rawItems.sorted(using: sortOrder)
        items = sorted.filter(\.isFolder) + sorted.filter { !$0.isFolder }
    }
}
