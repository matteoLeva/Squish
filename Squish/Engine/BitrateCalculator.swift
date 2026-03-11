import Foundation

enum BitrateCalculator {
    static let minimumVideoBitrate = 100_000 // 100 kbps floor

    /// Calculate video bitrate to hit a target file size.
    static func videoBitrate(
        targetBytes: Int64,
        durationSeconds: Double,
        audioBitrate: Int
    ) -> Int {
        let audioBytesTotal = Int64(Double(audioBitrate) / 8.0 * durationSeconds)
        let videoBytesTarget = max(targetBytes - audioBytesTotal, 0)
        let videoBitrate = Int(Double(videoBytesTarget) * 8.0 / durationSeconds)
        return max(videoBitrate, minimumVideoBitrate)
    }

    /// Estimate output file size in bytes given encoding parameters.
    static func estimatedOutputSize(
        videoBitrate: Int,
        durationSeconds: Double,
        audioBitrate: Int
    ) -> Int64 {
        let videoBytes = Int64(Double(videoBitrate) / 8.0 * durationSeconds)
        let audioBytes = Int64(Double(audioBitrate) / 8.0 * durationSeconds)
        return videoBytes + audioBytes
    }
}
