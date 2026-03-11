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
