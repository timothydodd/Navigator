import AppKit
import SwiftUI

/// What a Properties sheet is showing: one item, or several.
struct PropertiesTarget: Identifiable {
    let id = UUID()
    let urls: [URL]
}

/// The "Properties" sheet: kind, location, size and dates.
struct PropertiesView: View {
    let target: PropertiesTarget

    @Environment(\.dismiss) private var dismiss
    @State private var contents: FolderContents?

    private var single: FileItem? {
        target.urls.count == 1 ? FileItem(url: target.urls[0]) : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    LabeledContent("Type", value: single?.kind ?? "Multiple items")
                    if let first = target.urls.first {
                        LabeledContent("Location", value: first.deletingLastPathComponent().path)
                    }
                    LabeledContent("Size", value: sizeText)
                    if let contents, contents.files + contents.folders > 0, single?.isFolder != false {
                        LabeledContent("Contains", value: "\(contents.files) files, \(contents.folders) folders")
                    }
                } header: {
                    header
                }

                if let single {
                    Section {
                        if let created = Self.created(single.url) {
                            LabeledContent("Created", value: created.formatted(date: .long, time: .shortened))
                        }
                        if let modified = single.modified {
                            LabeledContent("Modified", value: modified.formatted(date: .long, time: .shortened))
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("OK") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding([.horizontal, .bottom])
        }
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .task { await measure() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            if let single {
                FileIcon(url: single.url)
                Text(single.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text("\(target.urls.count) items")
            }
        }
        .font(.headline)
        .foregroundStyle(.primary)
        .textCase(nil)
    }

    private var sizeText: String {
        guard let contents else { return "Calculating…" }
        let bytes = contents.bytes.formatted(.number)
        return "\(FileListView.formatSize(contents.bytes)) (\(bytes) bytes)"
    }

    private static func created(_ url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
    }

    /// Adds up sizes in the background; stops if the sheet is closed first.
    private func measure() async {
        let urls = target.urls
        let work = Task.detached(priority: .utility) { FolderContents.measure(urls) }
        let result = await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
        if !Task.isCancelled { contents = result }
    }
}

/// Total size and item counts for a set of files and folders, looking inside folders.
struct FolderContents: Sendable {
    var bytes: Int64 = 0
    var files = 0
    var folders = 0

    static func measure(_ urls: [URL]) -> FolderContents {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .fileSizeKey]
        var total = FolderContents()

        func add(_ url: URL, counted: Bool) -> Bool {
            let values = try? url.resourceValues(forKeys: keys)
            if values?.isDirectory == true {
                if counted { total.folders += 1 }
                return true
            }
            total.bytes += Int64(values?.fileSize ?? 0)
            if counted { total.files += 1 }
            return false
        }

        for url in urls {
            // The chosen items themselves only count when several are selected.
            guard add(url, counted: urls.count > 1) else { continue }
            let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
            while let child = walker?.nextObject() as? URL {
                if Task.isCancelled { return total }
                _ = add(child, counted: true)
            }
        }
        return total
    }
}
