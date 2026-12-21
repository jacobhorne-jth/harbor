import SwiftUI
import HarborCore

public struct InboxView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    private let nowReference: Date?

    @State private var editingTextID: UUID? = nil
    @State private var textDraft: String = ""
    @FocusState private var editFocused: Bool

    public init(store: HarborStore, nowReference: Date? = nil) {
        self.store = store
        self.nowReference = nowReference
    }

    private var currentNow: Date {
        nowReference ?? Date()
    }

    public var body: some View {
        let items = store.pendingCaptureItems

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Inbox")
                        .font(.system(size: 27, weight: .bold))
                        .tracking(-0.5)

                    Spacer()

                    if items.count > 1 {
                        Button("Clear all") {
                            for item in items {
                                store.deleteCaptureItem(id: item.id)
                            }
                        }
                        .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                        .harborCursor(.pointingHand)
                    }
                }

                QuickCaptureBar(store: store, placeholder: "Capture anything…")

                VStack(alignment: .leading, spacing: 0) {
                    if items.isEmpty {
                        HarborEmptyState(
                            systemImage: "tray",
                            title: "Inbox clear"
                        )
                        .frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                            captureRow(item)
                            if idx < items.count - 1 {
                                Rectangle()
                                    .fill(HarborTheme.borderSubtle(colorScheme))
                                    .frame(height: 1)
                                    .padding(.horizontal, 16)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(HarborTheme.panelBackground(colorScheme), in: RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                        .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                )
            }
            .padding(.horizontal, 32)
            .padding(.top, 28)
            .padding(.bottom, 28)
            .frame(maxWidth: HarborTheme.contentMaxWidth, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(HarborTheme.canvasBackground(colorScheme))
    }

    private func captureRow(_ item: CaptureItem) -> some View {
        let isEditing = editingTextID == item.id

        return HStack(alignment: .top, spacing: 12) {
            if item.source == .voice {
                Image(systemName: "mic.fill")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.top, 3)
                    .help("Voice capture")
            }

            if isEditing {
                TextField("Capture", text: $textDraft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
                    .focused($editFocused)
                    .onSubmit { commitEdit(for: item) }
                    .lineLimit(1...5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(item.text)
                    .font(.system(size: 14.5))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .harborCursor(.pointingHand)
                    .onTapGesture {
                        editingTextID = item.id
                        textDraft = item.text
                        DispatchQueue.main.async { editFocused = true }
                    }
            }

            HStack(spacing: 8) {
                if isEditing {
                    Button("Save") {
                        commitEdit(for: item)
                    }
                    .buttonStyle(HarborPrimaryButtonStyle())
                    .controlSize(.small)
                } else {
                    Text(relativeTimestamp(item.createdAt))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }

                Button {
                    store.deleteCaptureItem(id: item.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
                .help("Delete")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func commitEdit(for item: CaptureItem) {
        let trimmed = textDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && trimmed != item.text {
            var copy = item
            copy.text = trimmed
            store.updateCaptureItem(copy)
        }
        editingTextID = nil
        editFocused = false
    }

    private func relativeTimestamp(_ date: Date) -> String {
        let diff = currentNow.timeIntervalSince(date)
        if diff < 60 { return "Just now" }
        if diff < 3600 { return "\(Int(diff / 60))m ago" }
        if Calendar.current.isDate(date, inSameDayAs: currentNow) {
            return HarborTheme.timeFormatter.string(from: date)
        }
        if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: currentNow),
           Calendar.current.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return HarborTheme.shortDateLabel(date, reference: currentNow)
    }
}
