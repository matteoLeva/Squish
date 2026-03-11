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
