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
            // Primary navigation
            VStack(spacing: 3) {
                ForEach([HarborSection.today, .inbox, .calendar, .tasks, .habits, .timeBlocks, .lists]) { section in
                    navRow(section)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 18)

            Spacer(minLength: 8)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)
                .padding(.horizontal, 12)

            navRow(.settings)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
        }
        .frame(width: HarborTheme.sidebarWidth)
        .background(HarborTheme.sidebarBackground(colorScheme))
    }

    private func navRow(_ section: HarborSection) -> some View {
        let isSelected = selection == section
        return Button {
            selection = section
        } label: {
            HStack(spacing: 11) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: 20, alignment: .center)

                Text(section.title)
                    .font(.system(size: 14.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.76))

                Spacer()

                if section == .inbox {
                    let count = store.pendingCaptureItems.count
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                isSelected ? HarborTheme.controlSurface(colorScheme) : Color.clear,
                                in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                            )
                    }
                } else if section == .tasks {
                    let count = TodayPlanner.tasksForTodayList(tasks: store.tasks).count
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                isSelected ? HarborTheme.controlSurface(colorScheme) : Color.clear,
                                in: RoundedRectangle(cornerRadius: HarborTheme.chipRadius)
                            )
                    }
                } else if section == .timeBlocks && store.activeTimeBlock != nil {
                    Circle()
                        .fill(HarborTheme.categoryColor(for: store.activeTimeBlock?.categoryID, in: store.categoriesByID))
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(
                isSelected ? HarborTheme.panelBackground(colorScheme) : Color.clear,
                in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                    .strokeBorder(isSelected ? HarborTheme.border(colorScheme) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
