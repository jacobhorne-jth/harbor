import SwiftUI
import HarborCore

public struct SidebarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    @Binding public var selection: HarborSection
    public let onQuickAdd: () -> Void

    public init(
        store: HarborStore,
        selection: Binding<HarborSection>,
        onQuickAdd: @escaping () -> Void
    ) {
        self.store = store
        self._selection = selection
        self.onQuickAdd = onQuickAdd
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // App wordmark + quick add
            HStack(spacing: 8) {
                Text("Harbor")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Button(action: onQuickAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .help("Quick Add (⌘N)")
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)

            // Primary navigation
            VStack(spacing: 2) {
                ForEach([HarborSection.today, .calendar, .tasks, .timeBlocks]) { section in
                    navRow(section)
                }
            }
            .padding(.horizontal, 8)

            Spacer()

            Divider()
                .opacity(0.6)
                .padding(.horizontal, 10)

            navRow(.settings)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
        }
        .frame(width: 204)
        .background(sidebarBackground)
    }

    private func navRow(_ section: HarborSection) -> some View {
        let isSelected = selection == section
        return Button {
            selection = section
        } label: {
            HStack(spacing: 9) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: 18, alignment: .center)

                Text(section.title)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.82))

                Spacer()

                if section == .tasks {
                    let count = TodayPlanner.tasksForTodayList(tasks: store.tasks).count
                    if count > 0 {
                        Text("\(count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                } else if section == .timeBlocks && store.activeTimeBlock != nil {
                    Circle()
                        .fill(HarborTheme.categoryColor(for: store.activeTimeBlock?.categoryID, in: store.categoriesByID))
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                isSelected ? Color.primary.opacity(0.08) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var sidebarBackground: Color {
        if colorScheme == .dark {
            return Color(red: 0.135, green: 0.135, blue: 0.142)
        }
        return Color(red: 0.968, green: 0.968, blue: 0.973)
    }
}
