import SwiftUI
import HarborCore

public struct MenuBarPopoverView: View {
    @Bindable public var store: HarborStore
    public let onOpenMainWindow: () -> Void
    public let onQuickAdd: () -> Void
    public let onQuit: () -> Void

    public init(
        store: HarborStore,
        onOpenMainWindow: @escaping () -> Void,
        onQuickAdd: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.store = store
        self.onOpenMainWindow = onOpenMainWindow
        self.onQuickAdd = onQuickAdd
        self.onQuit = onQuit
    }

    public var body: some View {
        let now = Date()
        let snapshot = TodayPlanner.buildSnapshot(tasks: store.tasks, events: store.events, now: now)
        let topTasks = Array((snapshot.overdueTasks + snapshot.todayTasks).prefix(5))

        VStack(alignment: .leading, spacing: 10) {
            // Active block or quick-start categories
            if let active = store.activeTimeBlock {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let category = active.categoryID.flatMap { store.categoriesByID[$0] }
                    let color = category.map { Color(harborHex: $0.colorHex) } ?? Color.accentColor
                    HStack(spacing: 8) {
                        Circle()
                            .fill(color)
                            .frame(width: 7, height: 7)
                        Text(active.displayTitle(categoriesByID: store.categoriesByID))
                            .font(.callout.weight(.medium))
                            .lineLimit(1)
                        Spacer()
                        Text(TimeBlockAnalytics.formatElapsedTimer(active.rawElapsedSeconds(now: context.date)))
                            .font(.callout.monospacedDigit().weight(.medium))
                        Button {
                            store.stopActiveTimeBlock(at: context.date)
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 9))
                                .frame(width: 22, height: 22)
                                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 4))
                                .foregroundStyle(color)
                        }
                        .buttonStyle(.plain)
                        .help("Stop time block")
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                }
            } else if !store.activeCategories.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Start block")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    FlowLayout(spacing: 5) {
                        ForEach(store.activeCategories.prefix(6)) { cat in
                            Button {
                                store.startTimeBlock(categoryID: cat.id)
                            } label: {
                                HStack(spacing: 5) {
                                    CategoryDot(colorHex: cat.colorHex, size: 6)
                                    Text(cat.name)
                                        .font(.caption)
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if let upNext = snapshot.upNext {
                Divider().opacity(0.5)
                let event = upNext.occurrence.event
                let color = HarborTheme.categoryColor(for: event.categoryID, in: store.categoriesByID)
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(color)
                        .frame(width: 2.5, height: 18)
                    Text(upNext.isOngoing ? "Now" : "Up Next")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(upNext.isOngoing ? color : .secondary)
                    Text(event.title)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Spacer()
                    Text(HarborTheme.timeFormatter.string(from: upNext.occurrence.startAt))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if !topTasks.isEmpty {
                Divider().opacity(0.5)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Today")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(topTasks) { task in
                        Button {
                            store.toggleTaskCompletion(id: task.id)
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "circle")
                                    .font(.caption)
                                    .foregroundStyle(HarborTheme.priorityColor(for: task.priority))
                                Text(task.title)
                                    .font(.caption)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider().opacity(0.5)

            HStack(spacing: 8) {
                Button("Quick Add") {
                    onQuickAdd()
                }
                .controlSize(.small)

                Button("Open Harbor") {
                    onOpenMainWindow()
                }
                .controlSize(.small)

                Spacer()

                Button("Quit") {
                    onQuit()
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(width: 280)
    }
}
