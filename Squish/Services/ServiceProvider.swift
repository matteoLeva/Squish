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
