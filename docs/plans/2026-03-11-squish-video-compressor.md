# Squish — macOS Video Compressor Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS app that compresses video files to a target file size using hardware-accelerated encoding, with Finder Quick Action integration.

**Architecture:** SwiftUI single-window app backed by AVFoundation/VideoToolbox compression engine. NSServices integration for Finder context menu. XcodeGen for project generation from CLI.

**Tech Stack:** Swift 6.0, SwiftUI, AVFoundation, VideoToolbox, XcodeGen, macOS 14+

**Spec:** `docs/superpowers/specs/2026-03-11-squish-video-compressor-design.md`

---

## File Structure

```
/Users/levabpc/Squish/
├── project.yml                     # XcodeGen config
├── Squish/
│   ├── SquishApp.swift             # Entry point, services provider registration
│   ├── ContentView.swift           # Main window layout
│   ├── Views/
│   │   ├── DropZoneView.swift      # Drag & drop area
│   │   └── FileListView.swift      # Batch queue with progress bars
│   ├── Engine/
│   │   ├── CompressionEngine.swift # AVFoundation read/write pipeline
│   │   ├── BitrateCalculator.swift # Pure function: target size → bitrate
│   │   └── VideoValidator.swift    # Check supported formats, file existence
│   ├── Models/
│   │   ├── VideoItem.swift         # Single video in queue
│   │   ├── CompressionState.swift  # State enum per item
│   │   └── CompressionSettings.swift # Target size, codec prefs, UserDefaults
│   ├── Services/
│   │   └── ServiceProvider.swift   # NSServices handler for Finder integration
│   ├── Info.plist
│   └── Assets.xcassets/
│       └── AppIcon.appiconset/
│           └── Contents.json
├── SquishTests/
│   ├── BitrateCalculatorTests.swift
│   ├── VideoValidatorTests.swift
│   └── CompressionSettingsTests.swift
├── .gitignore
└── README.md
```

---

## Chunk 1: Project Setup + Core Models

### Task 1: Prerequisites

- [ ] **Step 1: Switch xcode-select to Xcode**

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

Expected: no output, exit 0

- [ ] **Step 2: Verify xcodebuild works**

```bash
xcodebuild -version
```

Expected: `Xcode 16.x` and `Build version ...`

- [ ] **Step 3: Install XcodeGen**

```bash
brew install xcodegen
```

Expected: `xcodegen` available in PATH

- [ ] **Step 4: Create project directory and .gitignore**

```bash
mkdir -p /Users/levabpc/Squish/{Squish/{Views,Engine,Models,Services,Assets.xcassets/AppIcon.appiconset},SquishTests}
cd /Users/levabpc/Squish && git init
```

- [ ] **Step 5: Write .gitignore**

Create `/Users/levabpc/Squish/.gitignore`:

```
# Xcode
build/
DerivedData/
*.xcodeproj/
*.xcworkspace/
xcuserdata/
*.pbxuser
*.mode1v3
*.mode2v3
*.perspectivev3

# macOS
.DS_Store
*.dmg

# Swift Package Manager
.build/
```

### Task 2: XcodeGen Configuration

**Files:**
- Create: `project.yml`

- [ ] **Step 1: Write project.yml**

```yaml
name: Squish
options:
  bundleIdPrefix: com.matteoleva
  deploymentTarget:
    macOS: "14.0"
  xcodeVersion: "16.0"
  minimumXcodeGenVersion: "2.38.0"

settings:
  base:
    SWIFT_VERSION: "6.0"
    MACOSX_DEPLOYMENT_TARGET: "14.0"

targets:
  Squish:
    type: application
    platform: macOS
    sources:
      - path: Squish
        excludes:
          - "**/*.plist"
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.matteoleva.squish
        PRODUCT_NAME: Squish
        INFOPLIST_FILE: Squish/Info.plist
        MARKETING_VERSION: "1.0.0"
        CURRENT_PROJECT_VERSION: "1"
        GENERATE_INFOPLIST_FILE: false
        CODE_SIGN_IDENTITY: "-"
        ENABLE_HARDENED_RUNTIME: true
    info:
      path: Squish/Info.plist

  SquishTests:
    type: bundle.unit-test
    platform: macOS
    sources:
      - path: SquishTests
    dependencies:
      - target: Squish
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.matteoleva.squish.tests
        GENERATE_INFOPLIST_FILE: true
```

- [ ] **Step 2: Write Info.plist**

Create `Squish/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Squish</string>
    <key>CFBundleDisplayName</key>
    <string>Squish</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleVersion</key>
    <string>$(CURRENT_PROJECT_VERSION)</string>
    <key>CFBundleShortVersionString</key>
    <string>$(MARKETING_VERSION)</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>LSMinimumSystemVersion</key>
    <string>$(MACOSX_DEPLOYMENT_TARGET)</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Video</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.movie</string>
                <string>public.mpeg-4</string>
                <string>com.apple.quicktime-movie</string>
                <string>public.avi</string>
            </array>
        </dict>
    </array>
    <key>NSServices</key>
    <array>
        <dict>
            <key>NSMenuItem</key>
            <dict>
                <key>default</key>
                <string>Riduci dimensione con Squish</string>
            </dict>
            <key>NSMessage</key>
            <string>compressFiles</string>
            <key>NSSendFileTypes</key>
            <array>
                <string>public.movie</string>
                <string>public.mpeg-4</string>
                <string>com.apple.quicktime-movie</string>
                <string>public.avi</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
```

- [ ] **Step 3: Write AppIcon Contents.json**

Create `Squish/Assets.xcassets/AppIcon.appiconset/Contents.json`:

```json
{
  "images": [
    {
      "idiom": "mac",
      "scale": "1x",
      "size": "16x16"
    },
    {
      "idiom": "mac",
      "scale": "2x",
      "size": "16x16"
    },
    {
      "idiom": "mac",
      "scale": "1x",
      "size": "32x32"
    },
    {
      "idiom": "mac",
      "scale": "2x",
      "size": "32x32"
    },
    {
      "idiom": "mac",
      "scale": "1x",
      "size": "128x128"
    },
    {
      "idiom": "mac",
      "scale": "2x",
      "size": "128x128"
    },
    {
      "idiom": "mac",
      "scale": "1x",
      "size": "256x256"
    },
    {
      "idiom": "mac",
      "scale": "2x",
      "size": "256x256"
    },
    {
      "idiom": "mac",
      "scale": "1x",
      "size": "512x512"
    },
    {
      "idiom": "mac",
      "scale": "2x",
      "size": "512x512"
    }
  ],
  "info": {
    "author": "xcode",
    "version": 1
  }
}
```

- [ ] **Step 4: Write stub entry point** (needed for builds to succeed from Task 3 onward)

Create `Squish/SquishApp.swift`:

```swift
import SwiftUI

@main
struct SquishApp: App {
    var body: some Scene {
        WindowGroup {
            Text("Squish")
        }
    }
}
```

Create `Squish/ContentView.swift` (stub):

```swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        Text("Squish")
    }
}
```

- [ ] **Step 5: Generate Xcode project**

```bash
cd /Users/levabpc/Squish && xcodegen generate
```

Expected: `⚙️  Generating plists...` `Created project at ...`

- [ ] **Step 6: Verify build**

```bash
cd /Users/levabpc/Squish
xcodebuild build -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -5
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 7: Commit scaffold**

```bash
cd /Users/levabpc/Squish
git add -A
git commit -m "chore: scaffold Squish project with XcodeGen"
```

### Task 3: Core Models

**Files:**
- Create: `Squish/Models/CompressionState.swift`
- Create: `Squish/Models/VideoItem.swift`
- Create: `Squish/Models/CompressionSettings.swift`

- [ ] **Step 1: Write CompressionState.swift**

```swift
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
```

- [ ] **Step 2: Write VideoItem.swift**

```swift
import Foundation

@Observable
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
```

- [ ] **Step 3: Write CompressionSettings.swift**

```swift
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
```

- [ ] **Step 4: Write CompressionSettings tests**

Create `SquishTests/CompressionSettingsTests.swift`:

```swift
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
```

- [ ] **Step 5: Regenerate Xcode project** (picks up new source files)

```bash
cd /Users/levabpc/Squish && xcodegen generate
```

- [ ] **Step 6: Build and run tests**

```bash
cd /Users/levabpc/Squish
xcodebuild test -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -20
```

Expected: `Testing complete` with all tests passed (Swift Testing output)

- [ ] **Step 7: Commit models**

```bash
cd /Users/levabpc/Squish
git add -A
git commit -m "feat: add core models — VideoItem, CompressionState, CompressionSettings"
```

---

## Chunk 2: Compression Engine + Tests

### Task 4: Bitrate Calculator

**Files:**
- Create: `Squish/Engine/BitrateCalculator.swift`
- Create: `SquishTests/BitrateCalculatorTests.swift`

- [ ] **Step 1: Write BitrateCalculator tests**

```swift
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
```

- [ ] **Step 2: Regenerate Xcode project and run tests to verify they fail**

```bash
cd /Users/levabpc/Squish && xcodegen generate
xcodebuild test -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | grep -E "(FAIL|error:|Build Failed)"
```

Expected: build error — `BitrateCalculator` not found

- [ ] **Step 3: Implement BitrateCalculator**

```swift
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
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
cd /Users/levabpc/Squish
xcodebuild test -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -20
```

Expected: all BitrateCalculator tests pass

- [ ] **Step 5: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add BitrateCalculator with target-size-to-bitrate conversion"
```

### Task 5: Video Validator

**Files:**
- Create: `Squish/Engine/VideoValidator.swift`
- Create: `SquishTests/VideoValidatorTests.swift`

- [ ] **Step 1: Write VideoValidator tests**

```swift
import Testing
import Foundation
@testable import Squish

@Suite("VideoValidator")
struct VideoValidatorTests {
    @Test func supportedExtensions() {
        #expect(VideoValidator.isSupported(URL(fileURLWithPath: "/tmp/video.mp4")))
        #expect(VideoValidator.isSupported(URL(fileURLWithPath: "/tmp/video.MOV")))
        #expect(VideoValidator.isSupported(URL(fileURLWithPath: "/tmp/video.avi")))
    }

    @Test func unsupportedExtensions() {
        #expect(!VideoValidator.isSupported(URL(fileURLWithPath: "/tmp/image.png")))
        #expect(!VideoValidator.isSupported(URL(fileURLWithPath: "/tmp/doc.pdf")))
        #expect(!VideoValidator.isSupported(URL(fileURLWithPath: "/tmp/song.mp3")))
    }

    @Test func outputURL() {
        let input = URL(fileURLWithPath: "/Users/test/video.mp4")
        let output = VideoValidator.outputURL(for: input)
        #expect(output.lastPathComponent == "video_squished.mp4")
        #expect(output.deletingLastPathComponent().path == "/Users/test")
    }

    @Test func outputURLPreservesDirectory() {
        let input = URL(fileURLWithPath: "/Desktop/my movie.mov")
        let output = VideoValidator.outputURL(for: input)
        #expect(output.lastPathComponent == "my movie_squished.mp4")
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
cd /Users/levabpc/Squish
xcodebuild test -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | grep -E "(FAIL|error:|cannot find)"
```

Expected: build error

- [ ] **Step 3: Implement VideoValidator**

```swift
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
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
cd /Users/levabpc/Squish
xcodebuild test -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -20
```

Expected: all pass

- [ ] **Step 5: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add VideoValidator — format checking and output path generation"
```

### Task 6: Compression Engine

**Files:**
- Create: `Squish/Engine/CompressionEngine.swift`

This is the core AVFoundation pipeline. Not unit-testable without real video files, so we'll test manually after building the UI.

- [ ] **Step 1: Write CompressionEngine**

```swift
import AVFoundation
import Foundation
import VideoToolbox

@Observable
final class CompressionEngine {
    var isProcessing = false

    func compress(
        item: VideoItem,
        settings: CompressionSettings
    ) async throws {
        await MainActor.run { item.state = .compressing(progress: 0) }

        let asset = AVURLAsset(url: item.url)
        let duration = try await asset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)

        guard durationSeconds > 0 else {
            throw CompressionError.invalidDuration
        }

        // Load tracks
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else {
            throw CompressionError.noVideoTrack
        }
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)

        let naturalSize = try await videoTrack.load(.naturalSize)
        let transform = try await videoTrack.load(.preferredTransform)

        // Calculate bitrate
        let videoBitrate = BitrateCalculator.videoBitrate(
            targetBytes: settings.targetSizeBytes,
            durationSeconds: durationSeconds,
            audioBitrate: settings.audioBitrate
        )

        let outputURL = VideoValidator.outputURL(for: item.url)
        try? FileManager.default.removeItem(at: outputURL)

        // Check HEVC hardware support, fallback to H.264
        let useHEVC: Bool
        if settings.useHEVC {
            var compat: CFDictionary?
            let status = VTCopySupportedPropertyDictionaryForEncoder(
                width: Int32(naturalSize.width),
                height: Int32(naturalSize.height),
                codecType: kCMVideoCodecType_HEVC,
                encoderSpecification: nil,
                encoderID: nil,
                supportedProperties: &compat
            )
            useHEVC = (status == noErr)
        } else {
            useHEVC = false
        }

        // --- Reader setup ---
        let reader = try AVAssetReader(asset: asset)

        let videoReaderOutput = AVAssetReaderTrackOutput(
            track: videoTrack,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ]
        )
        reader.add(videoReaderOutput)

        var audioReaderOutput: AVAssetReaderTrackOutput?
        if let audioTrack = audioTracks.first {
            let output = AVAssetReaderTrackOutput(
                track: audioTrack,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false
                ]
            )
            reader.add(output)
            audioReaderOutput = output
        }

        // --- Writer setup ---
        let writer = try AVAssetWriter(url: outputURL, fileType: .mp4)

        let codecType: AVVideoCodecType = useHEVC ? .hevc : .h264

        let videoWriterInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: codecType,
                AVVideoWidthKey: Int(naturalSize.width),
                AVVideoHeightKey: Int(naturalSize.height),
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: videoBitrate,
                    AVVideoMaxKeyFrameIntervalKey: 30,
                    AVVideoProfileLevelKey: useHEVC
                        ? kVTProfileLevel_HEVC_Main_AutoLevel
                        : AVVideoProfileLevelH264HighAutoLevel
                ] as [String: Any]
            ]
        )
        videoWriterInput.transform = transform
        videoWriterInput.expectsMediaDataInRealTime = false
        writer.add(videoWriterInput)

        var audioWriterInput: AVAssetWriterInput?
        if audioReaderOutput != nil {
            let input = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVEncoderBitRateKey: settings.audioBitrate,
                    AVSampleRateKey: 44100,
                    AVNumberOfChannelsKey: 2
                ]
            )
            input.expectsMediaDataInRealTime = false
            writer.add(input)
            audioWriterInput = input
        }

        // --- Transcode ---
        reader.startReading()
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        try await withThrowingTaskGroup(of: Void.self) { group in
            // Video track
            group.addTask {
                await self.processTrack(
                    readerOutput: videoReaderOutput,
                    writerInput: videoWriterInput,
                    label: "video",
                    durationSeconds: durationSeconds,
                    item: item
                )
            }

            // Audio track
            if let audioReaderOutput, let audioWriterInput {
                group.addTask {
                    await self.processTrack(
                        readerOutput: audioReaderOutput,
                        writerInput: audioWriterInput,
                        label: "audio",
                        durationSeconds: nil,
                        item: nil
                    )
                }
            }

            try await group.waitForAll()
        }

        await writer.finishWriting()

        guard writer.status == .completed else {
            throw CompressionError.encodingFailed(
                writer.error?.localizedDescription ?? "Unknown error"
            )
        }

        let outputSize = (try? FileManager.default
            .attributesOfItem(atPath: outputURL.path)[.size] as? Int64) ?? 0

        await MainActor.run {
            item.state = .completed(outputURL: outputURL, outputSize: outputSize)
        }
    }

    private func processTrack(
        readerOutput: AVAssetReaderTrackOutput,
        writerInput: AVAssetWriterInput,
        label: String,
        durationSeconds: Double?,
        item: VideoItem?
    ) async {
        await withCheckedContinuation { continuation in
            writerInput.requestMediaDataWhenReady(
                on: DispatchQueue(label: "com.squish.\(label)")
            ) {
                while writerInput.isReadyForMoreMediaData {
                    guard let buffer = readerOutput.copyNextSampleBuffer() else {
                        writerInput.markAsFinished()
                        continuation.resume()
                        return
                    }
                    if let durationSeconds, let item {
                        let pts = CMSampleBufferGetPresentationTimeStamp(buffer)
                        let progress = min(CMTimeGetSeconds(pts) / durationSeconds, 1.0)
                        Task { @MainActor in
                            item.state = .compressing(progress: progress)
                        }
                    }
                    writerInput.append(buffer)
                }
            }
        }
    }

    /// Compress a batch of items sequentially.
    func compressBatch(
        items: [VideoItem],
        settings: CompressionSettings
    ) async {
        isProcessing = true
        for item in items where item.state == .pending {
            do {
                try await compress(item: item, settings: settings)
            } catch {
                await MainActor.run {
                    item.state = .failed(error: error.localizedDescription)
                }
            }
        }
        isProcessing = false
    }
}

enum CompressionError: LocalizedError {
    case invalidDuration
    case noVideoTrack
    case encodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidDuration: return "Video has invalid duration"
        case .noVideoTrack: return "No video track found"
        case .encodingFailed(let msg): return "Encoding failed: \(msg)"
        }
    }
}
```

- [ ] **Step 2: Regenerate Xcode project and build**

```bash
cd /Users/levabpc/Squish && xcodegen generate
xcodebuild build -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -10
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 3: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add CompressionEngine — AVFoundation transcode pipeline with hardware HEVC"
```

---

## Chunk 3: SwiftUI UI

### Task 7: App Entry Point + Service Provider

**Files:**
- Modify: `Squish/SquishApp.swift` (replace stub from Task 2)
- Create: `Squish/Services/ServiceProvider.swift`

- [ ] **Step 1: Write ServiceProvider**

```swift
import AppKit
import Foundation

final class ServiceProvider: NSObject {
    static let filesReceivedNotification = Notification.Name("squish.filesReceived")

    @objc func compressFiles(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        guard let urls = pboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] else { return }

        let videoURLs = urls.filter { VideoValidator.isSupported($0) }
        guard !videoURLs.isEmpty else { return }

        NotificationCenter.default.post(
            name: Self.filesReceivedNotification,
            object: videoURLs
        )

        // Bring app to front
        NSApp.activate(ignoringOtherApps: true)
    }
}
```

- [ ] **Step 2: Replace SquishApp.swift stub** with full version

```swift
import SwiftUI
import UserNotifications

@main
struct SquishApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 500, minHeight: 400)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 600, height: 450)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Installa Quick Action Finder…") {
                    do {
                        try QuickActionInstaller.install()
                        let alert = NSAlert()
                        alert.messageText = "Quick Action installata!"
                        alert.informativeText = "Ora puoi fare tasto destro su un video nel Finder e scegliere 'Riduci dimensione con Squish' dal menu Azioni rapide."
                        alert.alertStyle = .informational
                        alert.runModal()
                    } catch {
                        let alert = NSAlert(error: error)
                        alert.runModal()
                    }
                }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let serviceProvider = ServiceProvider()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = serviceProvider
        NSUpdateDynamicServices()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let videoURLs = urls.filter { VideoValidator.isSupported($0) }
        guard !videoURLs.isEmpty else { return }
        NotificationCenter.default.post(
            name: ServiceProvider.filesReceivedNotification,
            object: videoURLs
        )
    }
}
```

- [ ] **Step 3: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add SquishApp entry point with NSServices and file open handling"
```

### Task 8: Drop Zone View

**Files:**
- Create: `Squish/Views/DropZoneView.swift`

- [ ] **Step 1: Write DropZoneView**

```swift
import SwiftUI
import UniformTypeIdentifiers

struct DropZoneView: View {
    let onDrop: ([URL]) -> Void
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "arrow.down.doc.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text("Trascina i video qui")
                .font(.title3)
                .foregroundStyle(.secondary)

            Text("MP4, MOV, AVI")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                    style: StrokeStyle(lineWidth: 2, dash: [8, 4])
                )
        }
        .contentShape(Rectangle())
        .onTapGesture {
            openFilePicker()
        }
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            handleDrop(providers)
            return true
        }
    }

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [
            UTType.mpeg4Movie,
            UTType.quickTimeMovie,
            UTType.avi
        ].compactMap { $0 }

        if panel.runModal() == .OK {
            onDrop(panel.urls)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) {
        var urls: [URL] = []
        let group = DispatchGroup()

        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: "public.file-url") { item, _ in
                defer { group.leave() }
                guard let data = item as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil),
                      VideoValidator.isSupported(url)
                else { return }
                urls.append(url)
            }
        }

        group.notify(queue: .main) {
            if !urls.isEmpty { onDrop(urls) }
        }
    }
}
```

- [ ] **Step 2: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add DropZoneView with drag & drop and file picker"
```

### Task 9: File List View

**Files:**
- Create: `Squish/Views/FileListView.swift`

- [ ] **Step 1: Write FileListView**

```swift
import SwiftUI

struct FileListView: View {
    let items: [VideoItem]
    let onRemove: (VideoItem) -> Void
    let onReveal: (URL) -> Void

    var body: some View {
        List {
            ForEach(items) { item in
                FileRowView(item: item, onReveal: onReveal)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            onRemove(item)
                        } label: {
                            Label("Rimuovi", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
    }
}

struct FileRowView: View {
    let item: VideoItem
    let onReveal: (URL) -> Void

    var body: some View {
        HStack(spacing: 12) {
            // File icon
            Image(systemName: iconName)
                .font(.title2)
                .foregroundStyle(iconColor)
                .frame(width: 28)

            // File info
            VStack(alignment: .leading, spacing: 2) {
                Text(item.fileName)
                    .font(.body)
                    .lineLimit(1)

                statusText
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Size badge
            Text(item.fileSizeFormatted)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())

            // Progress or result
            trailingContent
        }
        .padding(.vertical, 4)
    }

    private var iconName: String {
        switch item.state {
        case .pending: return "film"
        case .compressing: return "gear"
        case .completed: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }

    private var iconColor: Color {
        switch item.state {
        case .pending: return .secondary
        case .compressing: return .blue
        case .completed: return .green
        case .failed: return .red
        }
    }

    @ViewBuilder
    private var statusText: some View {
        switch item.state {
        case .pending:
            Text("In attesa")
        case .compressing(let progress):
            Text("Compressione… \(Int(progress * 100))%")
        case .completed(_, let outputSize):
            let saved = item.fileSize - outputSize
            let pct = Double(saved) / Double(item.fileSize) * 100
            Text("Fatto — risparmiato \(ByteCountFormatter.string(fromByteCount: saved, countStyle: .file)) (\(Int(pct))%)")
                .foregroundStyle(.green)
        case .failed(let error):
            Text(error)
                .foregroundStyle(.red)
        }
    }

    @ViewBuilder
    private var trailingContent: some View {
        switch item.state {
        case .compressing(let progress):
            ProgressView(value: progress)
                .frame(width: 80)
        case .completed(let url, _):
            Button {
                onReveal(url)
            } label: {
                Image(systemName: "folder")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Mostra nel Finder")
        default:
            EmptyView()
        }
    }
}
```

- [ ] **Step 2: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add FileListView with progress, status, and Finder reveal"
```

### Task 10: Main ContentView

**Files:**
- Modify: `Squish/ContentView.swift` (replace stub from Task 2)

- [ ] **Step 1: Replace ContentView stub** with full version

```swift
import SwiftUI
import UserNotifications

struct ContentView: View {
    @State private var items: [VideoItem] = []
    @State private var settings = CompressionSettings.loadLast()
    @State private var engine = CompressionEngine()
    @State private var alertMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            if items.isEmpty {
                DropZoneView(onDrop: addFiles)
                    .padding()
            } else {
                // Toolbar area
                settingsBar
                    .padding(.horizontal)
                    .padding(.top, 8)

                Divider()
                    .padding(.top, 8)

                // File list
                FileListView(
                    items: items,
                    onRemove: removeItem,
                    onReveal: revealInFinder
                )

                Divider()

                // Bottom bar
                bottomBar
                    .padding()
            }
        }
        .background(.ultraThinMaterial)
        .frame(minWidth: 500, minHeight: 400)
        .onReceive(
            NotificationCenter.default.publisher(
                for: ServiceProvider.filesReceivedNotification
            )
        ) { notification in
            if let urls = notification.object as? [URL] {
                addFiles(urls)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if !items.isEmpty {
                    Button {
                        addFilesFromPicker()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .help("Aggiungi file")
                }
            }
        }
        .alert("Attenzione", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK") { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "")
        }
    }

    // MARK: - Settings Bar

    private var settingsBar: some View {
        HStack(spacing: 16) {
            Text("Target:")
                .foregroundStyle(.secondary)

            TextField(
                "MB",
                value: $settings.targetSizeMB,
                format: .number.precision(.fractionLength(0))
            )
            .textFieldStyle(.roundedBorder)
            .frame(width: 60)

            Text("MB")
                .foregroundStyle(.secondary)

            Slider(
                value: $settings.targetSizeMB,
                in: 1...500,
                step: 1
            )

            Spacer()

            Text("\(items.count) file")
                .foregroundStyle(.tertiary)
                .font(.caption)
        }
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        HStack {
            Button("Cancella tutto") {
                items.removeAll()
            }
            .disabled(engine.isProcessing)

            Spacer()

            if engine.isProcessing {
                ProgressView()
                    .controlSize(.small)
                    .padding(.trailing, 8)
            }

            Button(action: startCompression) {
                Label(
                    engine.isProcessing ? "Comprimendo…" : "Squish!",
                    systemImage: "arrow.down.right.and.arrow.up.left"
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(engine.isProcessing || pendingCount == 0)
        }
    }

    // MARK: - Actions

    private var pendingCount: Int {
        items.filter { $0.state == .pending }.count
    }

    private func addFiles(_ urls: [URL]) {
        var skippedSmaller: [String] = []

        let newItems = urls
            .filter { VideoValidator.isSupported($0) }
            .filter { url in !items.contains { $0.url == url } }
            .compactMap { url -> VideoItem? in
                do {
                    try VideoValidator.validateForCompression(
                        url, targetBytes: settings.targetSizeBytes
                    )
                    return VideoItem(url: url)
                } catch is ValidationError {
                    skippedSmaller.append(url.lastPathComponent)
                    return nil
                } catch {
                    return VideoItem(url: url)
                }
            }

        items.append(contentsOf: newItems)

        if !skippedSmaller.isEmpty {
            alertMessage = "File gi\u{00E0} pi\u{00F9} piccoli del target (\(Int(settings.targetSizeMB))MB): \(skippedSmaller.joined(separator: ", "))"
        }
    }

    private func addFilesFromPicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.mpeg4Movie, .quickTimeMovie, .avi]
        if panel.runModal() == .OK {
            addFiles(panel.urls)
        }
    }

    private func removeItem(_ item: VideoItem) {
        items.removeAll { $0.id == item.id }
    }

    private func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func startCompression() {
        settings.save()
        let pending = items.filter { $0.state == .pending }
        Task {
            await engine.compressBatch(items: pending, settings: settings)
            sendCompletionNotification()
        }
    }

    private func sendCompletionNotification() {
        let completed = items.filter { $0.isCompleted }.count
        let content = UNMutableNotificationContent()
        content.title = "Squish"
        content.body = "\(completed) video compressi"
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
```

- [ ] **Step 2: Build**

```bash
cd /Users/levabpc/Squish
xcodebuild build -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -15
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 3: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add ContentView — main UI with settings, file list, and batch controls"
```

---

## Chunk 4: Quick Action, Polish, Distribution

### Task 11: Quick Action Installer

The NSServices entry in Info.plist (Task 2) handles the Services menu integration. For Finder Quick Actions specifically, we add a helper that creates and installs an Automator Quick Action workflow.

**Files:**
- Create: `Squish/Services/QuickActionInstaller.swift`

- [ ] **Step 1: Write QuickActionInstaller**

```swift
import Foundation

enum QuickActionInstaller {
    static let workflowName = "Riduci dimensione con Squish.workflow"

    static var servicesDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Services")
    }

    static var isInstalled: Bool {
        FileManager.default.fileExists(
            atPath: servicesDirectory
                .appendingPathComponent(workflowName).path
        )
    }

    static func install() throws {
        let servicesDir = servicesDirectory
        try FileManager.default.createDirectory(
            at: servicesDir,
            withIntermediateDirectories: true
        )

        let workflowDir = servicesDir.appendingPathComponent(workflowName)
        let contentsDir = workflowDir.appendingPathComponent("Contents")

        if FileManager.default.fileExists(atPath: workflowDir.path) {
            try FileManager.default.removeItem(at: workflowDir)
        }

        try FileManager.default.createDirectory(
            at: contentsDir,
            withIntermediateDirectories: true
        )

        // Info.plist
        let infoPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" \
        "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>NSServices</key>
            <array>
                <dict>
                    <key>NSMenuItem</key>
                    <dict>
                        <key>default</key>
                        <string>Riduci dimensione con Squish</string>
                    </dict>
                    <key>NSMessage</key>
                    <string>runWorkflowAsService</string>
                    <key>NSSendFileTypes</key>
                    <array>
                        <string>public.movie</string>
                    </array>
                </dict>
            </array>
        </dict>
        </plist>
        """

        // document.wflow — shell script action that opens files with Squish
        let wflow = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" \
        "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>AMApplicationBuild</key>
            <string>523</string>
            <key>AMApplicationVersion</key>
            <string>2.10</string>
            <key>actions</key>
            <array>
                <dict>
                    <key>action</key>
                    <dict>
                        <key>AMAccepts</key>
                        <dict>
                            <key>Container</key>
                            <string>List</string>
                            <key>Optional</key>
                            <false/>
                            <key>Types</key>
                            <array>
                                <string>com.apple.cocoa.path</string>
                            </array>
                        </dict>
                        <key>AMActionVersion</key>
                        <string>1.0.2</string>
                        <key>AMApplication</key>
                        <array>
                            <string>Automator</string>
                        </array>
                        <key>AMBundleIdentifier</key>
                        <string>com.apple.RunShellScript</string>
                        <key>AMParameters</key>
                        <dict>
                            <key>COMMAND_STRING</key>
                            <string>open -a Squish "$@"</string>
                            <key>CheckedForUserDefaultShell</key>
                            <true/>
                            <key>inputMethod</key>
                            <integer>1</integer>
                            <key>shell</key>
                            <string>/bin/zsh</string>
                            <key>source</key>
                            <string></string>
                        </dict>
                        <key>AMProvides</key>
                        <dict>
                            <key>Container</key>
                            <string>List</string>
                            <key>Types</key>
                            <array>
                                <string>com.apple.cocoa.path</string>
                            </array>
                        </dict>
                        <key>ActionBundlePath</key>
                        <string>/System/Library/Automator/Run Shell Script.action</string>
                        <key>ActionName</key>
                        <string>Run Shell Script</string>
                    </dict>
                </dict>
            </array>
            <key>connectors</key>
            <dict/>
            <key>workflowMetaData</key>
            <dict>
                <key>workflowTypeIdentifier</key>
                <string>com.apple.Automator.servicesMenu</string>
            </dict>
        </dict>
        </plist>
        """

        try infoPlist.write(
            to: contentsDir.appendingPathComponent("Info.plist"),
            atomically: true, encoding: .utf8
        )
        try wflow.write(
            to: contentsDir.appendingPathComponent("document.wflow"),
            atomically: true, encoding: .utf8
        )

        NSUpdateDynamicServices()
    }
}
```

**Note:** The "Install Quick Action" menu command is already included in the SquishApp.swift written in Task 7.

- [ ] **Step 2: Commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "feat: add Quick Action installer for Finder context menu"
```

### Task 12: Build, Run, Manual Test

- [ ] **Step 1: Regenerate and full build**

```bash
cd /Users/levabpc/Squish && xcodegen generate
xcodebuild build -project Squish.xcodeproj -scheme Squish \
  -destination 'platform=macOS' -configuration Release \
  -derivedDataPath build 2>&1 | tail -10
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 2: Run the app**

```bash
open /Users/levabpc/Squish/build/Build/Products/Release/Squish.app
```

- [ ] **Step 3: Manual test checklist**

1. Drag a video file into the drop zone → file appears in list
2. Set target to 10MB → slider and field update
3. Press "Squish!" → progress bar moves, file compresses
4. Check output file exists with `_squished.mp4` suffix
5. Click folder icon → Finder opens at output location
6. Squish menu → "Installa Quick Action Finder…" → success alert
7. Right-click video in Finder → Quick Actions → "Riduci dimensione con Squish"
8. App opens with file pre-loaded

- [ ] **Step 4: Run unit tests**

```bash
cd /Users/levabpc/Squish
xcodebuild test -project Squish.xcodeproj -scheme Squish -destination 'platform=macOS' 2>&1 | tail -20
```

Expected: all tests pass

- [ ] **Step 5: Final commit**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "chore: verify build and tests pass"
```

### Task 13: Distribution (.dmg)

- [ ] **Step 1: Create DMG**

```bash
cd /Users/levabpc/Squish

# Build release
xcodebuild build -project Squish.xcodeproj -scheme Squish \
  -configuration Release \
  -derivedDataPath build 2>&1 | tail -5

# Create DMG
hdiutil create -volname "Squish" \
  -srcfolder build/Build/Products/Release/Squish.app \
  -ov -format UDZO \
  Squish-1.0.0.dmg
```

Expected: `Squish-1.0.0.dmg` created in project root

- [ ] **Step 2: Commit and tag**

```bash
cd /Users/levabpc/Squish && git add -A
git commit -m "chore: add build instructions for DMG distribution"
git tag v1.0.0
```

**Note on notarization:** For distribution to others, the .dmg needs to be signed and notarized with an Apple Developer account. This requires:
1. `CODE_SIGN_IDENTITY` set to your Developer ID in project.yml
2. `xcrun notarytool submit Squish-1.0.0.dmg --apple-id <email> --team-id <team>`
3. `xcrun stapler staple Squish-1.0.0.dmg`

Without notarization, users will see "app from unidentified developer" and need to right-click → Open to bypass Gatekeeper. Notarization can be added later when distribution is needed.
