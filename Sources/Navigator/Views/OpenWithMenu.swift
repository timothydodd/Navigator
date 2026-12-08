import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// "Open With" and "Set Default App" submenus for one or more files.
/// The app list comes from the first file; opening applies to all of them.
struct OpenWithMenu: View {
    let files: [URL]

    var body: some View {
        if let first = files.first {
            let apps = OpenWithApps(for: first)

            Menu("Open With") {
                ForEach(apps.all, id: \.self) { app in
                    Button { open(with: app, apps: apps) } label: {
                        AppLabel(app: app, isDefault: app == apps.defaultApp)
                    }
                }
                if !apps.all.isEmpty { Divider() }
                Button("Other…") { if let app = chooseApp() { open(with: app, apps: apps) } }
            }

            if let type = apps.contentType {
                Menu("Set Default App for \(type.menuName)") {
                    ForEach(apps.all, id: \.self) { app in
                        Button { setDefault(app, for: type) } label: {
                            AppLabel(app: app, isDefault: app == apps.defaultApp)
                        }
                        .disabled(app == apps.defaultApp)
                    }
                    if !apps.all.isEmpty { Divider() }
                    Button("Other…") { if let app = chooseApp() { setDefault(app, for: type) } }
                }
            }
        }
    }

    private func open(with app: URL, apps: OpenWithApps) {
        // Ask before opening, so the question isn't left behind the other app's window.
        if app != apps.defaultApp, let type = apps.contentType, OpenWithPreferences.asksToSetDefault {
            askToSetDefault(app, for: type)
        }
        NSWorkspace.shared.open(files, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    private func askToSetDefault(_ app: URL, for type: UTType) {
        let alert = NSAlert()
        alert.messageText = "Make \(app.appName) the default app for \(type.sentenceName)?"
        alert.informativeText = "Choose Never Ask to stop seeing this question. You can turn it back on in Settings."
        alert.icon = NSWorkspace.shared.icon(forFile: app.path)
        alert.addButton(withTitle: "Yes")
        alert.addButton(withTitle: "No").keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: "Never Ask")

        switch alert.runModal() {
        case .alertFirstButtonReturn: setDefault(app, for: type)
        case .alertThirdButtonReturn: OpenWithPreferences.asksToSetDefault = false
        default: break
        }
    }

    private func setDefault(_ app: URL, for type: UTType) {
        NSWorkspace.shared.setDefaultApplication(at: app, toOpen: type) { error in
            guard let error else { return }
            DispatchQueue.main.async { NSAlert(error: error).runModal() }
        }
    }

    private func chooseApp() -> URL? {
        let panel = NSOpenPanel()
        panel.title = "Choose Application"
        panel.prompt = "Choose"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}

/// Whether choosing a non-default app in Open With offers to make it the default.
enum OpenWithPreferences {
    static let askToSetDefaultKey = "askToSetDefaultApp"

    static var asksToSetDefault: Bool {
        get { UserDefaults.standard.object(forKey: askToSetDefaultKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: askToSetDefaultKey) }
    }
}

/// The apps that can open a file, default first.
private struct OpenWithApps {
    let defaultApp: URL?
    let all: [URL]
    let contentType: UTType?

    init(for file: URL) {
        let workspace = NSWorkspace.shared
        let defaultApp = workspace.urlForApplication(toOpen: file)
        self.defaultApp = defaultApp
        contentType = (try? file.resourceValues(forKeys: [.contentTypeKey]))?.contentType

        // The same app can be installed in several places; keep one of each by name.
        var seen = Set<String>()
        let others = workspace.urlsForApplications(toOpen: file)
            .filter { $0 != defaultApp }
            .sorted { $0.appName.localizedStandardCompare($1.appName) == .orderedAscending }
            .filter { seen.insert($0.appName).inserted && $0.appName != defaultApp?.appName }
        all = (defaultApp.map { [$0] } ?? []) + others
    }
}

private struct AppLabel: View {
    let app: URL
    let isDefault: Bool

    var body: some View {
        Label {
            Text(isDefault ? "\(app.appName) (default)" : app.appName)
        } icon: {
            Image(nsImage: app.menuIcon)
        }
    }
}

private extension URL {
    var appName: String { FileManager.default.displayName(atPath: path) }

    var menuIcon: NSImage {
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }
}

private extension UTType {
    /// e.g. ".pdf Files", falling back to the type's description.
    var menuName: String {
        if let ext = preferredFilenameExtension { return ".\(ext) Files" }
        return localizedDescription ?? "This Kind"
    }

    /// The same, for the middle of a sentence: ".pdf files".
    var sentenceName: String {
        if let ext = preferredFilenameExtension { return ".\(ext) files" }
        return localizedDescription.map { "\($0) files" } ?? "files of this kind"
    }
}
