import AppKit

/// File actions for the current folder: clipboard, rename, new items, trash, zip.
extension BrowserTab {
    // MARK: Clipboard

    func copy(_ urls: [URL]) { FileClipboard.shared.write(urls, cut: false) }
    func cut(_ urls: [URL]) { FileClipboard.shared.write(urls, cut: true) }

    /// Pastes the clipboard's files into `folder`, or the current folder if nil.
    func paste(into folder: URL? = nil) {
        let destination = folder ?? url
        let sources = FileClipboard.shared.fileURLs
        guard !sources.isEmpty else { return }
        let move = FileClipboard.shared.isCutPending

        Task {
            let result = await Task.detached(priority: .userInitiated) {
                FileTransfer.transfer(sources, to: destination, move: move)
            }.value
            if move { FileClipboard.shared.finishCut() }
            if destination.path == url.path { reload(selecting: result.created) }
            if let error = result.error { Self.showError(error) }
        }
    }

    // MARK: Rename

    func beginRename(_ target: URL) {
        selection = [target]
        renamingURL = target
    }

    /// Ends an inline rename. A nil or unchanged name leaves the file alone.
    func commitRename(_ target: URL, to newName: String?) {
        guard renamingURL?.path == target.path else { return }
        renamingURL = nil

        guard let name = newName?.trimmingCharacters(in: .whitespaces),
              !name.isEmpty, name != target.lastPathComponent else { return }
        guard !name.contains("/"), name != ".", name != ".." else {
            Self.showError("\u{201C}\(name)\u{201D} can't be used as a name.")
            return
        }

        let renamed = target.deletingLastPathComponent().appendingPathComponent(name)
        do {
            try FileManager.default.moveItem(at: target, to: renamed)
            reload(selecting: [renamed])
        } catch {
            Self.showError(error.localizedDescription)
        }
    }

    // MARK: New items

    /// Creates a folder and starts renaming it, like Explorer.
    func newFolder() {
        let folder = FileTransfer.availableURL(in: url, name: "New Folder", isFolder: true, asCopy: false)
        create(folder) { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false) }
    }

    func newTextDocument() {
        let file = FileTransfer.availableURL(in: url, name: "New Text Document.txt", isFolder: false, asCopy: false)
        create(file) { try Data().write(to: file, options: .withoutOverwriting) }
    }

    private func create(_ target: URL, _ make: () throws -> Void) {
        do {
            try make()
            renamingURL = target
            reload(selecting: [target])
        } catch {
            Self.showError(error.localizedDescription)
        }
    }

    // MARK: Trash

    func moveToTrash(_ urls: [URL]) {
        for target in urls {
            do {
                try FileManager.default.trashItem(at: target, resultingItemURL: nil)
            } catch {
                Self.showError(error.localizedDescription)
                return
            }
        }
    }

    // MARK: Zip

    /// Zips the items into one archive next to them.
    func compress(_ urls: [URL]) {
        guard let first = urls.first else { return }
        let folder = first.deletingLastPathComponent()
        let base = urls.count == 1 ? first.deletingPathExtension().lastPathComponent : "Archive"
        let archive = FileTransfer.availableURL(in: folder, name: base + ".zip", isFolder: false, asCopy: false)

        Task {
            let error = await Task.detached(priority: .userInitiated) {
                FileTransfer.zip(urls, in: folder, to: archive)
            }.value
            if folder.path == url.path { reload(selecting: [archive]) }
            if let error { Self.showError(error) }
        }
    }

    // MARK: Errors

    /// Shown on the next run-loop turn so it never opens in the middle of a view update.
    private static func showError(_ message: String) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = message
            alert.runModal()
        }
    }
}

/// The disk work behind paste and zip. Safe to run off the main thread.
enum FileTransfer {
    struct Outcome: Sendable {
        var created: [URL] = []
        var error: String?
    }

    static func transfer(_ sources: [URL], to folder: URL, move: Bool) -> Outcome {
        let fm = FileManager.default
        var outcome = Outcome()

        for source in sources {
            let sameFolder = source.deletingLastPathComponent().path == folder.path
            if move && sameFolder { continue }
            if folder.path == source.path || folder.path.hasPrefix(source.path + "/") {
                outcome.error = "\u{201C}\(source.lastPathComponent)\u{201D} can't be put inside itself."
                break
            }

            let isFolder = (try? source.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            let target = availableURL(in: folder, name: source.lastPathComponent,
                                      isFolder: isFolder, asCopy: sameFolder)
            do {
                if move {
                    try fm.moveItem(at: source, to: target)
                } else {
                    try fm.copyItem(at: source, to: target)
                }
                outcome.created.append(target)
            } catch {
                outcome.error = error.localizedDescription
                break
            }
        }
        return outcome
    }

    /// A name that isn't taken in `folder`: "Report.txt", then "Report (2).txt", …
    /// With `asCopy`, "Report - Copy.txt", then "Report - Copy (2).txt", …
    static func availableURL(in folder: URL, name: String, isFolder: Bool, asCopy: Bool) -> URL {
        let parts = name as NSString
        // ".zshrc" is all name, no extension.
        let hasExtension = !isFolder && !parts.pathExtension.isEmpty && !parts.deletingPathExtension.isEmpty
        let stem = (hasExtension ? parts.deletingPathExtension : name) + (asCopy ? " - Copy" : "")
        let ext = hasExtension ? "." + parts.pathExtension : ""

        var counter = 1
        while true {
            let candidate = folder.appendingPathComponent(counter == 1 ? stem + ext : "\(stem) (\(counter))\(ext)")
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            counter += 1
        }
    }

    /// Returns an error message, or nil if the archive was written.
    static func zip(_ urls: [URL], in folder: URL, to archive: URL) -> String? {
        let process = Process()
        let errors = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.currentDirectoryURL = folder
        // -y keeps symlinks as links; "--" stops names starting with "-" being read as options.
        process.arguments = ["-r", "-q", "-y", archive.path, "--"] + urls.map(\.lastPathComponent)
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        do {
            try process.run()
        } catch {
            return error.localizedDescription
        }
        let output = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus != 0 else { return nil }
        let detail = String(data: output, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return detail.isEmpty ? "The items couldn't be compressed." : detail
    }
}
