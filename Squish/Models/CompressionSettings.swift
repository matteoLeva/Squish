import Foundation

struct CompressionSettings: Equatable {
    var targetSizeMB: Double = 30.0
    var useHEVC: Bool = true
    var audioBitrate: Int = 128_000

    var targetSizeBytes: Int64 {
        Int64(targetSizeMB * 1_000_000)
    }

    private static let key = "squish_targetSizeMB"

    static func loadLast() -> CompressionSettings {
        let mb = UserDefaults.standard.double(forKey: key)
        return CompressionSettings(targetSizeMB: mb > 0 ? mb : 30.0)
    }

    func save() {
        UserDefaults.standard.set(targetSizeMB, forKey: Self.key)
    }
}
