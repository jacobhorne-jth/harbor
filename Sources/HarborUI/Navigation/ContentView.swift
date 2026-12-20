import SwiftUI
import HarborCore

public extension Notification.Name {
    static let harborQuickAdd = Notification.Name("harbor.quickAdd")
    static let harborNavigate = Notification.Name("harbor.navigate")
    static let harborToggleSidebar = Notification.Name("harbor.toggleSidebar")
    static let harborDismissOverlay = Notification.Name("harbor.dismissOverlay")
}

public struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @State private var selection: HarborSection
    @State private var showingQuickAdd = false
    @State private var quickAddMode: QuickAddMode = .task
    @State private var editingTimeBlock: TimeBlock? = nil
    @State private var visibleUndoToast: UndoAction? = nil
    @State private var toastDismissTask: Task<Void, Never>? = nil
    private let nowReference: Date?

    public init(store: HarborStore, initialSection: HarborSection = .today, nowReference: Date? = nil) {
        self.store = store
        self._selection = State(initialValue: initialSection)
        self.nowReference = nowReference
    }

    public var body: some View {
        HStack(spacing: 0) {
            if !store.settings.sidebarCollapsed {
                SidebarView(
                    store: store,
                    selection: $selection,
                    onQuickAdd: {
                        quickAddMode = defaultQuickAddMode
                        showingQuickAdd = true
                    }
                )
                .transition(.move(edge: .leading).combined(with: .opacity))

                Rectangle()
                    .fill(HarborTheme.border(colorScheme))
                    .frame(width: 1)
            }

            VStack(spacing: 0) {
                if let activeBlock = store.activeTimeBlock, selection != .today && selection != .timeBlocks {
                    ActiveTimeBlockBar(
                        block: activeBlock,
                        categoriesByID: store.categoriesByID,
                        compact: true,
                        nowOverride: nowReference,
                        onStop: {
                            if let stopped = store.stopActiveTimeBlock(at: nowReference ?? Date()) {
                                editingTimeBlock = stopped
                            }
                        },
                        onEdit: {
                            editingTimeBlock = activeBlock
                        }
                    )
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }

                detailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(windowBackground)
            .overlay(alignment: .bottomTrailing) {
                if let toast = visibleUndoToast, store.canUndo {
                    HStack(spacing: 10) {
                        Text(toast.label)
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Button("Undo") {
                            store.undo()
                            visibleUndoToast = nil
                            toastDismissTask?.cancel()
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(HarborTheme.panelBackground(colorScheme), in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                            .strokeBorder(HarborTheme.borderStrong(colorScheme), lineWidth: 1)
                    )
                    .padding(16)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        store.updateSettings { $0.sidebarCollapsed.toggle() }
                    }
                } label: {
                    Image(systemName: "sidebar.leading")
                }
                .help("Toggle Sidebar (⌘\\)")
                .keyboardShortcut("\\", modifiers: [.command])
            }
        }
        .sheet(isPresented: $showingQuickAdd) {
            QuickAddSheet(store: store, initialMode: quickAddMode)
        }
        .sheet(item: $editingTimeBlock) { block in
            TimeBlockEditorSheet(store: store, block: block, isNewManualEntry: false)
        }
        .onReceive(NotificationCenter.default.publisher(for: .harborQuickAdd)) { _ in
            quickAddMode = defaultQuickAddMode
            showingQuickAdd = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .harborNavigate)) { note in
            if let section = note.object as? HarborSection {
                selection = section
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .harborToggleSidebar)) { _ in
            withAnimation(.easeInOut(duration: 0.16)) {
                store.updateSettings { $0.sidebarCollapsed.toggle() }
            }
        }
        .onChange(of: store.latestUndoAction?.id) { _, _ in
            guard let latest = store.latestUndoAction else {
                visibleUndoToast = nil
                return
            }
            toastDismissTask?.cancel()
            withAnimation(.easeInOut(duration: 0.16)) {
                visibleUndoToast = latest
            }
            toastDismissTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.16)) {
                    if visibleUndoToast?.id == latest.id {
                        visibleUndoToast = nil
                    }
                }
            }
        }
        .alert("Error", isPresented: Binding(
            get: { store.lastError != nil },
            set: { if !$0 { store.lastError = nil } }
        )) {
            Button("OK") { store.lastError = nil }
        } message: {
            Text(store.lastError ?? "")
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection {
        case .today:
            TodayView(
                store: store,
                nowReference: nowReference,
                onQuickAdd: {
                    quickAddMode = .task
                    showingQuickAdd = true
                },
                onEditTimeBlock: { block in
                    editingTimeBlock = block
                },
                onOpenCalendar: { selection = .calendar },
                onOpenTasks: { selection = .tasks },
                onOpenHabits: { selection = .habits }
            )
        case .calendar:
            CalendarView(store: store, initialDate: nowReference ?? Date(), nowReference: nowReference)
        case .tasks:
            TasksView(store: store)
        case .habits:
            HabitsView(store: store, nowReference: nowReference)
        case .timeBlocks:
            TimeBlocksView(store: store, initialDate: nowReference ?? Date(), nowReference: nowReference)
        case .lists:
            ListsView(store: store)
        case .settings:
            SettingsView(store: store)
        }
    }

    private var defaultQuickAddMode: QuickAddMode {
        switch selection {
        case .calendar: return .event
        case .timeBlocks: return .timeBlock
        default: return .task
        }
    }

    private var windowBackground: Color {
        HarborTheme.canvasBackground(colorScheme)
    }
}
