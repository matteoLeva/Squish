import Foundation

enum VideoValidator {
    static let supportedExtensions: Set<String> = ["mp4", "mov", "avi", "m4v"]

    static func isSupported(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    static func outputURL(for input: URL) -> URL {
        let directory = input.deletingLastPathComponent()
        let stem = input.deletingPathExtension().lastPathComponent
        return directory.appendingPathComponent("\(stem)_squished.mp4")
    }

    static func validateForCompression(
        _ url: URL,
        targetBytes: Int64
    ) throws {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ValidationError.fileNotFound(url.path)
        }
        guard isSupported(url) else {
            throw ValidationError.unsupportedFormat(url.pathExtension)
        }
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = attrs[.size] as? Int64 ?? 0
        if size <= targetBytes {
            throw ValidationError.alreadySmaller(
                currentSize: size, targetSize: targetBytes
            )
        }
    }
}

enum ValidationError: LocalizedError {
    case fileNotFound(String)
    case unsupportedFormat(String)
    case alreadySmaller(currentSize: Int64, targetSize: Int64)

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let path):
            return "File not found: \(path)"
        case .unsupportedFormat(let ext):
            return "Unsupported format: .\(ext). Use MP4, MOV, or AVI."
        case .alreadySmaller(let current, let target):
            let currentStr = ByteCountFormatter.string(fromByteCount: current, countStyle: .file)
            let targetStr = ByteCountFormatter.string(fromByteCount: target, countStyle: .file)
            return "File (\(currentStr)) is already smaller than target (\(targetStr))"
        }
    }
}
