import SwiftUI

struct StatusBar: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        HStack(spacing: 16) {
            Text(countText(tab.displayedItems.count, "item"))
            if !tab.selection.isEmpty {
                Text("\(countText(tab.selection.count, "item")) selected")
                if selectedSize > 0 {
                    Text(FileListView.formatSize(selectedSize))
                }
            }
            Spacer()
            if tab.isLoading {
                ProgressView().controlSize(.small)
            }
            if let free = freeSpace {
                Text("\(free) available")
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 24)
    }

    private var selectedSize: Int64 {
        tab.items.filter { tab.selection.contains($0.id) }.compactMap(\.size).reduce(0, +)
    }

    private var freeSpace: String? {
        let values = try? tab.url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        guard let bytes = values?.volumeAvailableCapacityForImportantUsage else { return nil }
        return FileListView.formatSize(bytes)
    }

    private func countText(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)\(n == 1 ? "" : "s")"
    }
}
