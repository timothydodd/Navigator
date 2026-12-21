import AppKit
import SwiftUI

/// The Settings window (⌘,).
struct SettingsView: View {
    @StateObject private var access = DiskAccess()
    @AppStorage(SidebarLayout.widthKey) private var sidebarWidth = SidebarLayout.defaultWidth
    @AppStorage(OpenWithPreferences.askToSetDefaultKey) private var asksToSetDefault = true

    var body: some View {
        Form {
            Section {
                LabeledContent("Full Disk Access") {
                    if access.hasFullDiskAccess {
                        Label("On", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Off", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                if !access.hasFullDiskAccess {
                    Text("Turn on Full Disk Access so Navigator can open every folder without asking each time. \(DiskAccess.canLinkToFullDiskAccess ? "In System Settings," : "In System Settings, open Full Disk Access near the bottom of Privacy & Security, then") switch on **Navigator**. If it isn't listed, click **+** and choose Navigator.app (use **Show Navigator in Finder** to find it), then quit and reopen Navigator.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !access.isRunningAsApp {
                    Text("You're running Navigator from Xcode or Terminal, so macOS gives permissions to that app instead. Run build/Navigator.app to set up Navigator's own permissions.")
                        .font(.callout)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack {
                    Button(DiskAccess.canLinkToFullDiskAccess ? "Open Full Disk Access Settings…" : "Open Privacy & Security Settings…") { access.openFullDiskAccessSettings() }
                        .buttonStyle(.borderedProminent)
                        .disabled(access.hasFullDiskAccess)
                    Button("Show Navigator in Finder") { access.revealAppInFinder() }
                        .disabled(!access.isRunningAsApp)
                    Spacer()
                    Button("Check Again") { access.refresh() }
                }
            } header: {
                Text("Permissions")
            } footer: {
                Button("Manage individual folder permissions…") { access.openFilesAndFoldersSettings() }
                    .buttonStyle(.link)
            }

            Section("Open With") {
                Toggle("Ask to make an app the default after choosing it", isOn: $asksToSetDefault)
            }

            Section("Sidebar") {
                LabeledContent("Width") {
                    HStack {
                        Text("\(Int(sidebarWidth)) pt").monospacedDigit()
                        Button("Reset") { sidebarWidth = SidebarLayout.defaultWidth }
                            .disabled(sidebarWidth == SidebarLayout.defaultWidth)
                    }
                }
                Text("Drag the line next to the sidebar to resize it; double-click it to reset.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540)
        .fixedSize(horizontal: false, vertical: true)
        // Re-check when coming back from System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            access.refresh()
        }
    }
}
