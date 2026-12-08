import AppKit

/// Files cut or copied to the system clipboard. The clipboard itself can't say
/// "these were cut", so that part is remembered here for as long as the
/// clipboard still holds what we put on it.
@MainActor
final class FileClipboard: ObservableObject {
    static let shared = FileClipboard()

    @Published private var cutPaths = Set<String>()
    private var cutChangeCount = -1
    private let board = NSPasteboard.general

    func write(_ urls: [URL], cut: Bool) {
        guard !urls.isEmpty else { return }
        board.clearContents()
        board.writeObjects(urls as [NSURL])
        cutPaths = cut ? Set(urls.map(\.path)) : []
        cutChangeCount = board.changeCount
    }

    /// The files on the clipboard, whichever app put them there.
    var fileURLs: [URL] {
        let found = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        return (found as? [URL]) ?? []
    }

    /// True if pasting should move the files rather than copy them.
    var isCutPending: Bool {
        !cutPaths.isEmpty && board.changeCount == cutChangeCount
    }

    func isCut(_ url: URL) -> Bool {
        isCutPending && cutPaths.contains(url.path)
    }

    /// Call after a cut has been pasted: the files have moved, so empty the clipboard.
    func finishCut() {
        if isCutPending { board.clearContents() }
        cutPaths = []
    }
}
