import Foundation

/// One entry in a folder listing.
struct FileItem: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let isFolder: Bool
    let isHidden: Bool
    let size: Int64?
    let modified: Date?
    let kind: String

    var id: URL { url }

    // Non-optional sort keys for table columns.
    var sortSize: Int64 { size ?? -1 }
    var sortModified: Date { modified ?? .distantPast }

    static let resourceKeys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isHiddenKey,
        .fileSizeKey, .contentModificationDateKey, .localizedTypeDescriptionKey,
    ]

    init(url: URL) {
        let values = try? url.resourceValues(forKeys: Set(Self.resourceKeys))
        var isDirectory = values?.isDirectory ?? false
        let isPackage = values?.isPackage ?? false

        // Follow symlinks (e.g. /tmp) so linked folders behave like folders.
        if values?.isSymbolicLink == true {
            let resolved = try? url.resolvingSymlinksInPath()
                .resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            isDirectory = resolved?.isDirectory ?? false
        }

        self.url = url
        self.name = url.lastPathComponent
        self.isFolder = isDirectory && !isPackage
        self.isHidden = values?.isHidden ?? url.lastPathComponent.hasPrefix(".")
        self.size = isFolder ? nil : values?.fileSize.map(Int64.init)
        self.modified = values?.contentModificationDate
        self.kind = values?.localizedTypeDescription ?? (isFolder ? "Folder" : "Document")
    }
}

enum DirectoryLoader {
    static func load(_ url: URL, showHidden: Bool) -> Result<[FileItem], Error> {
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: FileItem.resourceKeys,
                options: showHidden ? [] : [.skipsHiddenFiles]
            )
            return .success(urls.map(FileItem.init(url:)))
        } catch {
            return .failure(error)
        }
    }

    /// Sub-folders only, for the sidebar tree.
    static func subfolders(of url: URL) -> [URL] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        return urls
            .filter {
                let v = try? $0.resourceValues(forKeys: Set(keys))
                return v?.isDirectory == true && v?.isPackage != true
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
