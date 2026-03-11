import Foundation

@Observable
@MainActor
final class VideoItem: Identifiable {
    let id = UUID()
    let url: URL
    let fileName: String
    let fileSize: Int64
    var state: CompressionState = .pending

    init(url: URL) {
        self.url = url
        self.fileName = url.lastPathComponent
        self.fileSize = (try? FileManager.default
            .attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
    }

    var fileSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    var isProcessing: Bool {
        if case .compressing = state { return true }
        return false
    }

    var isCompleted: Bool {
        if case .completed = state { return true }
        return false
    }
}
