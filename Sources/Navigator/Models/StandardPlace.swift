import Foundation

enum StandardPlace {
    case home, desktop, documents, downloads, pictures, music, movies, applications

    var url: URL {
        let fm = FileManager.default
        func user(_ dir: FileManager.SearchPathDirectory) -> URL {
            fm.urls(for: dir, in: .userDomainMask).first ?? fm.homeDirectoryForCurrentUser
        }
        switch self {
        case .home: return fm.homeDirectoryForCurrentUser
        case .desktop: return user(.desktopDirectory)
        case .documents: return user(.documentDirectory)
        case .downloads: return user(.downloadsDirectory)
        case .pictures: return user(.picturesDirectory)
        case .music: return user(.musicDirectory)
        case .movies: return user(.moviesDirectory)
        case .applications: return URL(fileURLWithPath: "/Applications")
        }
    }
}

extension URL {
    /// Name as Finder shows it ("Macintosh HD" for "/").
    var displayName: String {
        FileManager.default.displayName(atPath: path)
    }

    var isRoot: Bool { standardizedFileURL.path == "/" }
}
