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
