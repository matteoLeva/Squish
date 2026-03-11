import Foundation

enum CompressionState: Equatable {
    case pending
    case compressing(progress: Double)
    case completed(outputURL: URL, outputSize: Int64)
    case failed(error: String)

    static func == (lhs: CompressionState, rhs: CompressionState) -> Bool {
        switch (lhs, rhs) {
        case (.pending, .pending): return true
        case (.compressing(let a), .compressing(let b)): return a == b
        case (.completed(let urlA, let sizeA), .completed(let urlB, let sizeB)):
            return urlA == urlB && sizeA == sizeB
        case (.failed(let a), .failed(let b)): return a == b
        default: return false
        }
    }
}
