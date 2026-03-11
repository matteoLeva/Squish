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
            alertMessage = "File già più piccoli del target (\(Int(settings.targetSizeMB))MB): \(skippedSmaller.joined(separator: ", "))"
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
