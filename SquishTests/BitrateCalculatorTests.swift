import Testing
@testable import Squish

@Suite("BitrateCalculator")
struct BitrateCalculatorTests {
    @Test func basicCalculation() {
        // 30MB target, 60 seconds, 128kbps audio
        let bitrate = BitrateCalculator.videoBitrate(
            targetBytes: 30_000_000,
            durationSeconds: 60.0,
            audioBitrate: 128_000
        )
        // 30MB = 240_000_000 bits. Audio = 128_000 * 60 = 7_680_000 bits = 960_000 bytes
        // Video bytes = 30_000_000 - 960_000 = 29_040_000
        // Video bitrate = 29_040_000 * 8 / 60 = 3_872_000
        #expect(bitrate == 3_872_000)
    }

    @Test func shortVideo() {
        // 10MB target, 5 seconds
        let bitrate = BitrateCalculator.videoBitrate(
            targetBytes: 10_000_000,
            durationSeconds: 5.0,
            audioBitrate: 128_000
        )
        // Audio bytes = 128_000/8 * 5 = 80_000
        // Video bytes = 10_000_000 - 80_000 = 9_920_000
        // Bitrate = 9_920_000 * 8 / 5 = 15_872_000
        #expect(bitrate == 15_872_000)
    }

    @Test func minimumBitrateFloor() {
        // Tiny target: 0.1MB for 600 second video → should floor at 100kbps
        let bitrate = BitrateCalculator.videoBitrate(
            targetBytes: 100_000,
            durationSeconds: 600.0,
            audioBitrate: 128_000
        )
        #expect(bitrate == 100_000)
    }

    @Test func estimatedOutputSize() {
        let size = BitrateCalculator.estimatedOutputSize(
            videoBitrate: 4_000_000,
            durationSeconds: 60.0,
            audioBitrate: 128_000
        )
        // Video: 4_000_000/8 * 60 = 30_000_000
        // Audio: 128_000/8 * 60 = 960_000
        // Total: 30_960_000
        #expect(size == 30_960_000)
    }
}
