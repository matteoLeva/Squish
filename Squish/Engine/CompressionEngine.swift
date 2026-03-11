import AVFoundation
import Foundation
import VideoToolbox

@Observable
@MainActor
final class CompressionEngine {
    var isProcessing = false

    func compress(
        item: VideoItem,
        settings: CompressionSettings
    ) async throws {
        item.state = .compressing(progress: 0)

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
                encoderIDOut: nil,
                supportedPropertiesOut: &compat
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

        // Process video track with progress reporting via a sendable callback
        let onProgress: @Sendable (Double) -> Void = { [weak item] progress in
            Task { @MainActor [weak item] in
                item?.state = .compressing(progress: progress)
            }
        }

        await processTrack(
            readerOutput: videoReaderOutput,
            writerInput: videoWriterInput,
            label: "video",
            durationSeconds: durationSeconds,
            onProgress: onProgress
        )

        if let audioReaderOutput, let audioWriterInput {
            await processTrack(
                readerOutput: audioReaderOutput,
                writerInput: audioWriterInput,
                label: "audio",
                durationSeconds: nil,
                onProgress: nil
            )
        }

        await writer.finishWriting()

        guard writer.status == .completed else {
            throw CompressionError.encodingFailed(
                writer.error?.localizedDescription ?? "Unknown error"
            )
        }

        let outputSize = (try? FileManager.default
            .attributesOfItem(atPath: outputURL.path)[.size] as? Int64) ?? 0

        item.state = .completed(outputURL: outputURL, outputSize: outputSize)
    }

    private func processTrack(
        readerOutput: AVAssetReaderTrackOutput,
        writerInput: AVAssetWriterInput,
        label: String,
        durationSeconds: Double?,
        onProgress: (@Sendable (Double) -> Void)?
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
                    if let durationSeconds, let onProgress {
                        let pts = CMSampleBufferGetPresentationTimeStamp(buffer)
                        let progress = min(CMTimeGetSeconds(pts) / durationSeconds, 1.0)
                        onProgress(progress)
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
                item.state = .failed(error: error.localizedDescription)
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
