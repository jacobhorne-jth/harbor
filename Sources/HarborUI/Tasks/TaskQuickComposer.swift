import SwiftUI
import HarborCore

/// Todoist-style inline task composer with quick Date, Deadline, colored Category,
/// and Priority chips plus real-time natural-language date detection.
public struct TaskQuickComposer: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var store: HarborStore
    public var defaultListType: TaskListType
    public var defaultCategoryID: UUID?
    public var defaultScheduledDate: Date?
    public var referenceDate: Date
    public var startsExpanded: Bool
    public var placeholder: String
    public var onAdded: (() -> Void)?
    public var onCancel: (() -> Void)?

    @State private var isExpanded: Bool
    @State private var title: String = ""
    @State private var scheduledDate: Date?
    @State private var scheduledHasTime: Bool = false
    @State private var dueDate: Date? = nil
    @State private var dueHasTime: Bool = false
    @State private var categoryID: UUID?
    @State private var priority: TaskPriority = .none
    @State private var showingDatePopover = false
    @State private var showingDeadlinePopover = false
    @FocusState private var inputFocused: Bool

    public init(
        store: HarborStore,
        defaultListType: TaskListType = .haveToDo,
        defaultCategoryID: UUID? = nil,
        defaultScheduledDate: Date? = nil,
        referenceDate: Date = Date(),
        startsExpanded: Bool = false,
        placeholder: String = "Add a task...",
        onAdded: (() -> Void)? = nil,
        onCancel: (() -> Void)? = nil
    ) {
        self.store = store
        self.defaultListType = defaultListType
        self.defaultCategoryID = defaultCategoryID
        self.defaultScheduledDate = defaultScheduledDate
        self.referenceDate = referenceDate
        self.startsExpanded = startsExpanded
        self.placeholder = placeholder
        self.onAdded = onAdded
        self.onCancel = onCancel
        self._isExpanded = State(initialValue: startsExpanded)
        self._scheduledDate = State(initialValue: defaultScheduledDate)
        self._categoryID = State(initialValue: defaultCategoryID)
    }

    public var body: some View {
        if isExpanded {
            expandedCard
        } else {
            collapsedBar
        }
    }

    private var collapsedBar: some View {
        Button {
            resetDefaults()
            withAnimation(.easeOut(duration: 0.14)) {
                isExpanded = true
            }
            DispatchQueue.main.async {
                inputFocused = true
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(placeholder)
                    .font(.system(size: 14.5))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(HarborTheme.panelBackground(colorScheme), in: RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
            .overlay(
                RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                    .strokeBorder(HarborTheme.border(colorScheme), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .harborCursor(.pointingHand)
    }

    private var expandedCard: some View {
        let parsed = NaturalDateParser.parse(title, referenceDate: referenceDate)
        let effectiveDate = scheduledDate ?? parsed.scheduledDate
        let effectiveHasTime = scheduledDate != nil ? scheduledHasTime : parsed.scheduledHasTime
        let isNaturalPreview = scheduledDate == nil && parsed.scheduledDate != nil

        return VStack(alignment: .leading, spacing: 10) {
            TextField(placeholder, text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .medium))
                .focused($inputFocused)
                .onSubmit(submit)
                .padding(.horizontal, 14)
                .padding(.top, 12)

            // Todoist-style quick metadata chips
            HStack(spacing: 7) {
                // Date chip
                dateChip(
                    date: effectiveDate,
                    hasTime: effectiveHasTime,
                    recurrence: parsed.recurrence,
                    isPreview: isNaturalPreview,
                    icon: "calendar",
                    emptyTitle: "Date",
                    tint: effectiveDate.map { dateTint(for: $0) } ?? .secondary,
                    isPresented: $showingDatePopover,
                    onClear: effectiveDate != nil && !isNaturalPreview ? {
                        scheduledDate = nil
                        scheduledHasTime = false
                    } : nil
                ) {
                    TaskDatePopover(
                        date: $scheduledDate,
                        hasTime: $scheduledHasTime,
                        referenceDate: referenceDate,
                        onSelect: {
                            if !scheduledHasTime {
                                showingDatePopover = false
                            }
                        }
                    )
                }

                // Deadline chip
                dateChip(
                    date: dueDate,
                    hasTime: dueHasTime,
                    recurrence: nil,
                    isPreview: false,
                    icon: "flag",
                    emptyTitle: "Deadline",
                    tint: dueDate != nil ? HarborTheme.warningColor : .secondary,
                    isPresented: $showingDeadlinePopover,
                    onClear: dueDate != nil ? {
                        dueDate = nil
                        dueHasTime = false
                    } : nil
                ) {
                    TaskDatePopover(
                        date: $dueDate,
                        hasTime: $dueHasTime,
                        referenceDate: referenceDate,
                        onSelect: {
                            if !dueHasTime {
                                showingDeadlinePopover = false
                            }
                        }
                    )
                }

                // Colored Category chip
                CategoryPicker(
                    store: store,
                    selection: $categoryID,
                    noneTitle: "Category",
                    style: .borderless
                )
                .padding(.horizontal, 4)
                .frame(height: 28)
                .background(
                    HarborTheme.controlSurface(colorScheme),
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(
                            categoryID.flatMap { store.categoriesByID[$0] }.map { Color(harborHex: $0.colorHex).opacity(0.6) } ?? HarborTheme.borderSubtle(colorScheme),
                            lineWidth: 1
                        )
                )

                // Priority menu chip
                Menu {
                    ForEach(TaskPriority.allCases) { p in
                        Button {
                            priority = p
                        } label: {
                            Text(p.displayName)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: priority == .none ? "exclamationmark.circle" : "exclamationmark.circle.fill")
                            .font(.system(size: 11.5))
                        Text(priority == .none ? "Priority" : priority.displayName)
                            .font(.system(size: 12, weight: priority == .none ? .medium : .semibold))
                    }
                    .foregroundStyle(priority == .none ? Color.secondary : HarborTheme.priorityColor(for: priority))
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(HarborTheme.controlSurface(colorScheme), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(
                                priority == .none ? HarborTheme.borderSubtle(colorScheme) : HarborTheme.priorityColor(for: priority).opacity(0.55),
                                lineWidth: 1
                            )
                    )
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .harborCursor(.pointingHand)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)

            Rectangle()
                .fill(HarborTheme.borderSubtle(colorScheme))
                .frame(height: 1)

            HStack(spacing: 8) {
                if let rec = parsed.recurrence {
                    HStack(spacing: 4) {
                        Image(systemName: "repeat")
                            .font(.system(size: 10.5))
                        Text(rec.shortLabel)
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
                }

                Spacer()

                if onCancel != nil || !startsExpanded || !title.isEmpty {
                    Button(startsExpanded && onCancel == nil ? "Clear" : "Cancel") {
                        title = ""
                        resetDefaults()
                        if let onCancel {
                            onCancel()
                        } else if !startsExpanded {
                            withAnimation(.easeOut(duration: 0.12)) {
                                isExpanded = false
                            }
                        }
                    }
                    .buttonStyle(HarborSecondaryButtonStyle(compact: true))
                    .keyboardShortcut(.cancelAction)
                }

                Button("Add task", action: submit)
                    .buttonStyle(HarborPrimaryButtonStyle())
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .background(HarborTheme.panelBackground(colorScheme), in: RoundedRectangle(cornerRadius: HarborTheme.panelRadius))
        .overlay(
            RoundedRectangle(cornerRadius: HarborTheme.panelRadius)
                .strokeBorder(HarborTheme.borderStrong(colorScheme), lineWidth: 1)
        )
        .onChange(of: defaultCategoryID) { _, newValue in
            if title.isEmpty { categoryID = newValue }
        }
        .onChange(of: defaultScheduledDate) { _, newValue in
            if title.isEmpty { scheduledDate = newValue }
        }
    }

    @ViewBuilder
    private func dateChip<PopoverContent: View>(
        date: Date?,
        hasTime: Bool,
        recurrence: RecurrenceRule?,
        isPreview: Bool,
        icon: String,
        emptyTitle: String,
        tint: Color,
        isPresented: Binding<Bool>,
        onClear: (() -> Void)?,
        @ViewBuilder popover: @escaping () -> PopoverContent
    ) -> some View {
        HStack(spacing: 4) {
            Button {
                isPresented.wrappedValue.toggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.system(size: 11.5))
                    Text(date.map { HarborTheme.shortDateLabel($0, hasTime: hasTime, reference: referenceDate) } ?? emptyTitle)
                        .font(.system(size: 12, weight: date != nil ? .semibold : .medium))
                        .lineLimit(1)
                }
                .foregroundStyle(date != nil ? tint : .secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .harborCursor(.pointingHand)

            if let onClear {
                Button(action: onClear) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(tint.opacity(0.75))
                        .padding(2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .harborCursor(.pointingHand)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(
            date != nil ? tint.opacity(isPreview ? 0.10 : 0.14) : HarborTheme.controlSurface(colorScheme),
            in: RoundedRectangle(cornerRadius: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    date != nil ? tint.opacity(isPreview ? 0.45 : 0.6) : HarborTheme.borderSubtle(colorScheme),
                    style: isPreview ? StrokeStyle(lineWidth: 1, dash: [3, 2]) : StrokeStyle(lineWidth: 1)
                )
        )
        .popover(isPresented: isPresented, arrowEdge: .bottom) {
            popover()
        }
    }

    private func dateTint(for date: Date) -> Color {
        let cal = Calendar.current
        if cal.isDate(date, inSameDayAs: referenceDate) {
            return Color(red: 0.13, green: 0.77, blue: 0.37)
        }
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: referenceDate),
           cal.isDate(date, inSameDayAs: tomorrow) {
            return Color(red: 0.96, green: 0.62, blue: 0.04)
        }
        if cal.startOfDay(for: date) < cal.startOfDay(for: referenceDate) {
            return HarborTheme.overdueColor
        }
        return Color(red: 0.55, green: 0.36, blue: 0.96)
    }

    private func resetDefaults() {
        scheduledDate = defaultScheduledDate
        scheduledHasTime = false
        dueDate = nil
        dueHasTime = false
        categoryID = defaultCategoryID
        priority = .none
    }

    private func submit() {
        let raw = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let parsed = NaturalDateParser.parse(raw, referenceDate: referenceDate)
        let finalTitle = parsed.title.isEmpty ? raw : parsed.title
        let finalScheduled = scheduledDate ?? parsed.scheduledDate
        let finalScheduledHasTime = scheduledDate != nil ? scheduledHasTime : parsed.scheduledHasTime

        store.createTask(
            title: finalTitle,
            listType: defaultListType,
            categoryID: categoryID,
            scheduledDate: finalScheduled,
            scheduledHasTime: finalScheduled != nil ? finalScheduledHasTime : false,
            dueDate: dueDate,
            dueHasTime: dueDate != nil ? dueHasTime : false,
            recurrence: parsed.recurrence,
            priority: priority
        )
        title = ""
        resetDefaults()
        inputFocused = true
        onAdded?()
    }
}
