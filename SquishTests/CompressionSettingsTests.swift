import Testing
@testable import Squish

@Suite("CompressionSettings")
struct CompressionSettingsTests {
    @Test func targetSizeBytesCalculation() {
        let settings = CompressionSettings(targetSizeMB: 30.0)
        #expect(settings.targetSizeBytes == 30_000_000)
    }

    @Test func targetSizeBytesWithSmallValue() {
        let settings = CompressionSettings(targetSizeMB: 1.0)
        #expect(settings.targetSizeBytes == 1_000_000)
    }

    @Test func defaultValues() {
        let settings = CompressionSettings()
        #expect(settings.targetSizeMB == 30.0)
        #expect(settings.useHEVC == true)
        #expect(settings.audioBitrate == 128_000)
    }
}
