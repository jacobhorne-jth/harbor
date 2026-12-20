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
                    .tracking(-0.15)
                    .foregroundStyle(.primary)
                Spacer()
                Button(action: onQuickAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(
                            HarborTheme.panelBackground(colorScheme),
                            in: RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: HarborTheme.controlRadius)
                                .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .help("Quick Add (⌘N)")
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 14)

            // Primary navigation
            VStack(spacing: 2) {
                ForEach([HarborSection.today, .calendar, .tasks, .timeBlocks]) { section in
                    navRow(section)
                }
            }
            .padding(.horizontal, 8)

            Spacer()

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)
                .padding(.horizontal, 10)

            navRow(.settings)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
        }
        .frame(width: 204)
        .background(HarborTheme.sidebarBackground(colorScheme))
    }

    private func navRow(_ section: HarborSection) -> some View {
        let isSelected = selection == section
        return Button {
            selection = section
        } label: {
            HStack(spacing: 9) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .frame(width: 18, alignment: .center)

                Text(section.title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.80))

                Spacer()

                if section == .tasks {
                    let count = TodayPlanner.tasksForTodayList(tasks: store.tasks).count
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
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
