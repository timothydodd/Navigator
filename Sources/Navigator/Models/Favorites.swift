import Foundation

/// Folders pinned to "Quick access", saved in UserDefaults.
@MainActor
final class Favorites: ObservableObject {
    @Published private(set) var urls: [URL]
    private let key = "pinnedFolders"

    init() {
        if let paths = UserDefaults.standard.stringArray(forKey: key) {
            urls = paths.map { URL(fileURLWithPath: $0) }
        } else {
            let places: [StandardPlace] = [.home, .desktop, .documents, .downloads, .pictures, .applications]
            urls = places.map(\.url)
        }
    }

    func isPinned(_ url: URL) -> Bool {
        urls.contains(url.standardizedFileURL)
    }

    func pin(_ url: URL) {
        guard !isPinned(url) else { return }
        urls.append(url.standardizedFileURL)
        save()
    }

    func unpin(_ url: URL) {
        urls.removeAll { $0 == url.standardizedFileURL }
        save()
    }

    private func save() {
        UserDefaults.standard.set(urls.map(\.path), forKey: key)
    }
}
