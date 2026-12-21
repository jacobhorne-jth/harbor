import Foundation
import SwiftUI
import AppKit
import HarborCore
import HarborUI

@MainActor
private func seedDemoStore(now: Date) throws -> HarborStore {
    let repo = try HarborRepository.openInMemory()
    let store = HarborStore(repository: repo)
    let cal = Calendar.current
    let todayStart = cal.startOfDay(for: now)

    func at(_ dayOffset: Int, hour: Int, minute: Int = 0) -> Date {
        let day = cal.date(byAdding: .day, value: dayOffset, to: todayStart) ?? todayStart
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    let research = store.createCategory(name: "Research", colorHex: "#7C3AED")!
    let work = store.createCategory(name: "Work", colorHex: "#2563EB")!
    let health = store.createCategory(name: "Health", colorHex: "#059669")!
    let personal = store.createCategory(name: "Personal", colorHex: "#D97706")!
    let social = store.createCategory(name: "Social", colorHex: "#E11D48")!
    let learning = store.createCategory(name: "Learning", colorHex: "#0D9488")!

    let deepFocus = store.createLabel(name: "Deep Focus", colorHex: "#6366F1")!
    let quick = store.createLabel(name: "Quick", colorHex: "#14B8A6")!

    // Birthdays (demo in-memory only)
    _ = store.createBirthday(name: "Maya", month: 12, day: 24, birthYear: 1998)
    _ = store.createBirthday(name: "Alex", month: 12, day: 21)

    // Tasks
    let t1 = store.createTask(
        title: "Finalize quarterly roadmap",
        listType: .haveToDo,
        categoryID: work.id,
        labelIDs: [deepFocus.id],
        scheduledDate: at(0, hour: 0),
        dueDate: at(0, hour: 17),
        dueHasTime: true,
        priority: .high,
        subtasks: [
            TaskSubtask(title: "Confirm engineering estimates", isCompleted: true),
            TaskSubtask(title: "Share draft with team", isCompleted: false)
        ]
    )!
    _ = store.createTask(
        title: "Submit expense report",
        listType: .haveToDo,
        categoryID: work.id,
        labelIDs: [quick.id],
        dueDate: at(-1, hour: 0),
        priority: .medium
    )
    _ = store.createTask(
        title: "Review literature notes",
        listType: .haveToDo,
        categoryID: research.id,
        scheduledDate: at(0, hour: 0),
        recurrence: RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2, 4, 6]),
        priority: .medium
    )
    _ = store.createTask(
        title: "Renew passport photo",
        listType: .haveToDo,
        categoryID: personal.id,
        scheduledDate: at(0, hour: 0),
        priority: .low
    )
    _ = store.createTask(
        title: "Schedule physical exam",
        listType: .haveToDo,
        categoryID: health.id,
        scheduledDate: at(2, hour: 0)
    )
    _ = store.createTask(
        title: "Explore watercolor tutorials",
        listType: .wantToDo,
        categoryID: personal.id,
        scheduledDate: at(0, hour: 0)
    )
    _ = store.createTask(
        title: "Organize bookshelf",
        listType: .wantToDo,
        categoryID: personal.id
    )

    // Events
    _ = store.createEvent(
        title: "Team sync",
        startAt: at(0, hour: 9, minute: 0),
        endAt: at(0, hour: 9, minute: 45),
        categoryID: work.id
    )
    let deepWork = store.createEvent(
        title: "Finalize quarterly roadmap",
        startAt: at(0, hour: 10, minute: 0),
        endAt: at(0, hour: 12, minute: 0),
        categoryID: work.id,
        linkedTaskID: t1.id
    )!
    _ = store.createEvent(
        title: "Lunch with Maya",
        startAt: at(0, hour: 12, minute: 30),
        endAt: at(0, hour: 13, minute: 30),
        categoryID: personal.id
    )
    _ = store.createEvent(
        title: "Literature seminar",
        location: "SSL 152",
        startAt: at(0, hour: 14, minute: 0),
        endAt: at(0, hour: 15, minute: 15),
        categoryID: research.id
    )
    _ = store.createEvent(
        title: "Strength training",
        startAt: at(0, hour: 17, minute: 30),
        endAt: at(0, hour: 18, minute: 30),
        categoryID: health.id
    )
    // Overlapping event to verify column packing
    _ = store.createEvent(
        title: "Design review",
        startAt: at(0, hour: 14, minute: 30),
        endAt: at(0, hour: 15, minute: 30),
        categoryID: work.id
    )
    _ = store.createEvent(
        title: "Reading group",
        location: "DBH 1100",
        startAt: at(-1, hour: 11, minute: 0),
        endAt: at(-1, hour: 12, minute: 0),
        categoryID: research.id
    )
    _ = store.createEvent(
        title: "Planning session",
        startAt: at(1, hour: 10, minute: 0),
        endAt: at(1, hour: 11, minute: 30),
        categoryID: work.id
    )
    _ = store.createEvent(
        title: "Long run",
        startAt: at(2, hour: 7, minute: 30),
        endAt: at(2, hour: 9, minute: 0),
        categoryID: health.id
    )
    _ = store.createEvent(
        title: "Offsite prep",
        startAt: at(0, hour: 0, minute: 0),
        endAt: at(0, hour: 0, minute: 0),
        isAllDay: true,
        categoryID: work.id
    )
    // Additional realistic week events across all days, durations, overlaps & uncategorized accent
    _ = store.createEvent(
        title: "Morning run",
        location: "Riverside Trail",
        startAt: at(-5, hour: 7, minute: 30),
        endAt: at(-5, hour: 8, minute: 30),
        categoryID: health.id
    )
    _ = store.createEvent(
        title: "Lab seminar",
        location: "CS 302",
        startAt: at(-5, hour: 10, minute: 0),
        endAt: at(-5, hour: 11, minute: 30),
        categoryID: research.id
    )
    _ = store.createEvent(
        title: "Architecture sync",
        startAt: at(-4, hour: 9, minute: 0),
        endAt: at(-4, hour: 10, minute: 0),
        categoryID: work.id
    )
    _ = store.createEvent(
        title: "Spanish tutor",
        startAt: at(-4, hour: 11, minute: 0),
        endAt: at(-4, hour: 12, minute: 0),
        categoryID: learning.id
    )
    _ = store.createEvent(
        title: "Dinner w/ Alex",
        location: "Bistro 4th",
        startAt: at(-4, hour: 18, minute: 0),
        endAt: at(-4, hour: 19, minute: 30),
        categoryID: social.id
    )
    // 3-way overlap on Wednesday to evaluate cascade clarity
    _ = store.createEvent(
        title: "Deep reading",
        startAt: at(-3, hour: 13, minute: 0),
        endAt: at(-3, hour: 15, minute: 0),
        categoryID: research.id
    )
    _ = store.createEvent(
        title: "Product critique",
        startAt: at(-3, hour: 13, minute: 30),
        endAt: at(-3, hour: 14, minute: 30),
        categoryID: work.id
    )
    _ = store.createEvent(
        title: "Quick check-in",
        startAt: at(-3, hour: 14, minute: 0),
        endAt: at(-3, hour: 14, minute: 45),
        categoryID: nil // Uncategorized -> tasteful default sapphire accent
    )
    _ = store.createEvent(
        title: "Physio session",
        startAt: at(-2, hour: 8, minute: 0),
        endAt: at(-2, hour: 8, minute: 45),
        categoryID: health.id
    )
    _ = store.createEvent(
        title: "Focus block",
        location: "Library 2F",
        startAt: at(-2, hour: 10, minute: 0),
        endAt: at(-2, hour: 12, minute: 30),
        categoryID: learning.id
    )
    _ = store.createEvent(
        title: "Dentist appt",
        startAt: at(-1, hour: 15, minute: 0),
        endAt: at(-1, hour: 16, minute: 0),
        categoryID: nil // Uncategorized default accent
    )
    _ = store.createEvent(
        title: "Coffee catch-up",
        location: "Sightglass",
        startAt: at(-1, hour: 9, minute: 0),
        endAt: at(-1, hour: 9, minute: 45),
        categoryID: social.id
    )
    _ = store.createEvent(
        title: "Flight booking",
        startAt: at(-6, hour: 14, minute: 0),
        endAt: at(-6, hour: 14, minute: 30),
        categoryID: personal.id
    )
    _ = store.createEvent(
        title: "Study group",
        location: "Room 204",
        startAt: at(-6, hour: 11, minute: 0),
        endAt: at(-6, hour: 12, minute: 30),
        categoryID: learning.id
    )

    // Completed time blocks across the week
    _ = store.createManualTimeBlock(
        activityName: "Paper reading",
        categoryID: research.id,
        startedAt: at(-2, hour: 9, minute: 0),
        endedAt: at(-2, hour: 11, minute: 10),
        adjustedDurationSeconds: 2 * 3600 + 15 * 60
    )
    _ = store.createManualTimeBlock(
        activityName: "Roadmap draft",
        categoryID: work.id,
        startedAt: at(-1, hour: 10, minute: 0),
        endedAt: at(-1, hour: 12, minute: 30),
        adjustedDurationSeconds: 2 * 3600 + 30 * 60,
        linkedTaskID: t1.id
    )
    _ = store.createManualTimeBlock(
        activityName: "Gym session",
        categoryID: health.id,
        startedAt: at(-1, hour: 17, minute: 0),
        endedAt: at(-1, hour: 18, minute: 0),
        adjustedDurationSeconds: 3600
    )
    _ = store.createManualTimeBlock(
        activityName: "Morning sync & triage",
        categoryID: work.id,
        startedAt: at(0, hour: 8, minute: 30),
        endedAt: at(0, hour: 9, minute: 45),
        adjustedDurationSeconds: 75 * 60
    )
    // Active running block (32m 14s elapsed at now)
    _ = store.startTimeBlock(
        activityName: "Finalize quarterly roadmap",
        categoryID: work.id,
        linkedTaskID: t1.id,
        linkedEventID: deepWork.id,
        startedAt: now.addingTimeInterval(-(32 * 60 + 14))
    )

    // Sample habits with colorful streak history (green done, yellow partial, red missed, gray rest)
    let habitStart = cal.date(byAdding: .day, value: -16, to: todayStart) ?? todayStart
    let readHabit = store.createHabit(name: "Read", kind: .duration, targetValue: 30, unit: "min", categoryID: research.id, createdAt: habitStart)!
    let gymHabit = store.createHabit(name: "Gym", kind: .frequency, targetValue: 4, categoryID: health.id, createdAt: habitStart)!
    let waterHabit = store.createHabit(name: "Hydrate", kind: .count, targetValue: 8, unit: "glasses", categoryID: health.id, createdAt: habitStart)!
    let sleepHabit = store.createHabit(name: "No phone in bed", kind: .avoidance, categoryID: personal.id, createdAt: habitStart)!

    for offset in -13...0 {
        let d = cal.date(byAdding: .day, value: offset, to: todayStart) ?? todayStart
        // Read: strong green streak with 1 rest day and 1 yellow partial
        if offset == -5 {
            store.logHabitDay(habitID: readHabit.id, date: d, value: 0, isSkipped: true)
        } else if offset == -9 {
            store.logHabitDay(habitID: readHabit.id, date: d, value: 15)
        } else if offset < 0 {
            store.logHabitDay(habitID: readHabit.id, date: d, value: 35)
        } else {
            store.logHabitDay(habitID: readHabit.id, date: d, value: 30)
        }

        // Gym: 4x/week
        if [-1, -3, -5, -6, -8, -10, -12, -13].contains(offset) {
            store.logHabitDay(habitID: gymHabit.id, date: d, value: 1)
        }

        // Hydrate: mix of green, yellow partial, and 2 missed red
        if offset == 0 {
            store.logHabitDay(habitID: waterHabit.id, date: d, value: 5)
        } else if offset == -2 || offset == -6 {
            store.logHabitDay(habitID: waterHabit.id, date: d, value: 4)
        } else if offset == -4 || offset == -11 {
            // missed
        } else {
            store.logHabitDay(habitID: waterHabit.id, date: d, value: 8)
        }

        // Avoidance: 1 slip 7 days ago, pending today
        if offset == -7 {
            store.logHabitDay(habitID: sleepHabit.id, date: d, value: 0, isFailed: true)
        }
    }

    // Sample shopping & wish list items (:memory: only)
    let milk = store.createShoppingItem(name: "Oat milk", quantity: "2", storeName: "Trader Joe's", listName: "Groceries", categoryID: personal.id)!
    _ = store.createShoppingItem(name: "Greek yogurt", listName: "Groceries", categoryID: health.id)
    _ = store.createShoppingItem(name: "AAA batteries", quantity: "1 pack", storeName: "Target", listName: "Household")
    store.toggleShoppingItemPurchased(id: milk.id)
    _ = store.createShoppingItem(name: "Fresh berries", quantity: "2 lb", storeName: "Trader Joe's", listName: "Groceries", categoryID: health.id)

    _ = store.createWishListItem(name: "Keychron K3 Max", urlString: "https://keychron.com", price: 94, notes: "Brown switches", priority: .high, categoryID: work.id)
    _ = store.createWishListItem(name: "Espresso grinder", price: 249, priority: .medium, categoryID: personal.id)
    _ = store.createWishListItem(name: "Standing desk mat", price: 68, categoryID: health.id)

    // Sample capture items (:memory: only)
    _ = store.createCaptureItem(text: "Pick up dish soap and coffee beans", source: .voice, createdAt: now.addingTimeInterval(-12 * 60))
    _ = store.createCaptureItem(text: "Look into portable tripod for travel", source: .text, createdAt: now.addingTimeInterval(-85 * 60))
    _ = store.createCaptureItem(text: "Email Maya about Thursday flight tomorrow", source: .voice, createdAt: now.addingTimeInterval(-260 * 60))
    if let archivedDump = store.createCaptureItem(text: "Idea: compare standing desk cable trays", source: .text, createdAt: now.addingTimeInterval(-28 * 3600)) {
        store.markCaptureProcessed(id: archivedDump.id, target: "archived", now: now.addingTimeInterval(-20 * 3600))
    }

    return store
}

@MainActor
private func renderPNG<V: View>(
    view: V,
    size: CGSize,
    appearance: NSAppearance.Name,
    outputURL: URL
) throws {
    let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
    hosting.appearance = NSAppearance(named: appearance)

    let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: size),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.appearance = NSAppearance(named: appearance)
    window.backgroundColor = appearance == .darkAqua ? NSColor(calibratedWhite: 0.12, alpha: 1) : .windowBackgroundColor
    window.contentView = hosting
    window.setContentSize(size)
    hosting.frame = NSRect(origin: .zero, size: size)
    hosting.layoutSubtreeIfNeeded()

    RunLoop.main.run(until: Date().addingTimeInterval(0.08))
    hosting.layoutSubtreeIfNeeded()

    guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
        throw NSError(domain: "HarborSnapshot", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate bitmap rep"])
    }
    hosting.cacheDisplay(in: hosting.bounds, to: rep)

    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "HarborSnapshot", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    try png.write(to: outputURL, options: .atomic)
}

@MainActor
private func mainAsync() throws {
    let args = CommandLine.arguments
    var outputPath = "/tmp/harbor-snapshots"
    if let idx = args.firstIndex(of: "--output"), idx + 1 < args.count {
        outputPath = args[idx + 1]
    }
    let outputDir = URL(fileURLWithPath: outputPath, isDirectory: true)
    try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

    let _ = NSApplication.shared
    let cal = Calendar.current
    let now = cal.date(bySettingHour: 10, minute: 32, second: 14, of: Date()) ?? Date()
    let store = try seedDemoStore(now: now)
    let size = CGSize(width: 1440, height: 860)

    let specs: [(String, HarborSection, CalendarViewMode?)] = [
        ("today", .today, nil),
        ("inbox", .inbox, nil),
        ("tasks", .tasks, nil),
        ("habits", .habits, nil),
        ("calendar-week", .calendar, .week),
        ("calendar-month", .calendar, .month),
        ("calendar-agenda", .calendar, .agenda),
        ("timeblocks", .timeBlocks, nil),
        ("lists-shopping", .lists, nil),
        ("settings", .settings, nil)
    ]

    for (name, section, calMode) in specs {
        if let calMode {
            store.updateSettings { $0.defaultCalendarMode = calMode }
        }
        for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
            let root = ContentView(store: store, initialSection: section, nowReference: now)
                .environment(\.colorScheme, swiftScheme)
            let url = outputDir.appendingPathComponent("\(name)-\(schemeLabel).png")
            try renderPNG(view: root, size: size, appearance: nsAppearance, outputURL: url)
            print("Wrote \(url.path)")
        }
    }

    // Today empty state snapshots (fresh empty in-memory database)
    let emptyStore = HarborStore(repository: try HarborRepository.openInMemory())
    for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
        let root = ContentView(store: emptyStore, initialSection: .today, nowReference: now)
            .environment(\.colorScheme, swiftScheme)
        let url = outputDir.appendingPathComponent("today-empty-\(schemeLabel).png")
        try renderPNG(view: root, size: size, appearance: nsAppearance, outputURL: url)
        print("Wrote \(url.path)")
    }

    // Today overflow snapshot (18 tasks + 14 events to verify internal panel scrolling)
    let overflowStore = try seedDemoStore(now: now)
    let workCat = overflowStore.activeCategories.first { $0.name == "Work" }?.id
    let todayStart = cal.startOfDay(for: now)
    for i in 1...14 {
        _ = overflowStore.createTask(
            title: "Follow-up task \(i)",
            listType: .haveToDo,
            categoryID: workCat,
            scheduledDate: todayStart
        )
    }
    for i in 0..<8 {
        let s = cal.date(bySettingHour: 8 + i, minute: 15, second: 0, of: todayStart) ?? todayStart
        _ = overflowStore.createEvent(
            title: "Check-in \(i + 1)",
            startAt: s,
            endAt: s.addingTimeInterval(1800),
            categoryID: workCat
        )
    }
    for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
        let root = ContentView(store: overflowStore, initialSection: .today, nowReference: now)
            .environment(\.colorScheme, swiftScheme)
        let url = outputDir.appendingPathComponent("today-overflow-\(schemeLabel).png")
        try renderPNG(view: root, size: size, appearance: nsAppearance, outputURL: url)
        print("Wrote \(url.path)")
    }

    // Wide desktop framing check (populated Today)
    let wideRoot = ContentView(store: store, initialSection: .today, nowReference: now)
        .environment(\.colorScheme, .light)
    let wideURL = outputDir.appendingPathComponent("today-wide-light.png")
    try renderPNG(view: wideRoot, size: CGSize(width: 1480, height: 860), appearance: .aqua, outputURL: wideURL)
    print("Wrote \(wideURL.path)")

    // Calendar floating quick-create popover snapshot
    let previewPending = PendingSlotCreation(
        startAt: cal.date(bySettingHour: 11, minute: 0, second: 0, of: now) ?? now,
        endAt: cal.date(bySettingHour: 12, minute: 30, second: 0, of: now) ?? now,
        categoryID: store.activeCategories.first?.id,
        dayIndex: 4,
        totalDays: 7
    )
    store.updateSettings { $0.defaultCalendarMode = .week }
    for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
        let popoverView = CalendarView(
            store: store,
            initialMode: .week,
            initialDate: now,
            nowReference: now,
            initialPendingCreation: previewPending
        )
        .environment(\.colorScheme, swiftScheme)
        let url = outputDir.appendingPathComponent("calendar-popover-\(schemeLabel).png")
        try renderPNG(view: popoverView, size: size, appearance: nsAppearance, outputURL: url)
        print("Wrote \(url.path)")
    }

    // Wish List tab snapshots
    for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
        let wishRoot = ListsView(store: store, initialTab: .wishList)
            .environment(\.colorScheme, swiftScheme)
        let url = outputDir.appendingPathComponent("lists-wishlist-\(schemeLabel).png")
        try renderPNG(view: wishRoot, size: size, appearance: nsAppearance, outputURL: url)
        print("Wrote \(url.path)")
    }

    // Menu bar popover snapshot
    for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
        let popover = MenuBarPopoverView(
            store: store,
            onOpenMainWindow: {},
            onQuickAdd: {},
            onQuit: {}
        )
        .background(swiftScheme == .dark ? Color(red: 0.14, green: 0.14, blue: 0.15) : Color.white)
        .environment(\.colorScheme, swiftScheme)
        let url = outputDir.appendingPathComponent("menubar-\(schemeLabel).png")
        try renderPNG(view: popover, size: CGSize(width: 280, height: 320), appearance: nsAppearance, outputURL: url)
        print("Wrote \(url.path)")
    }

    // EventQuickCard, EventEditorSheet, and CategoryDropdownListPreview snapshots
    if let sampleEvent = store.events.first(where: { $0.location != "" }) ?? store.events.first {
        for (schemeLabel, nsAppearance, swiftScheme) in [("light", NSAppearance.Name.aqua, ColorScheme.light), ("dark", NSAppearance.Name.darkAqua, ColorScheme.dark)] {
            let quickCard = ZStack {
                Color.black.opacity(swiftScheme == .dark ? 0.35 : 0.14)
                EventQuickCard(store: store, eventID: sampleEvent.id, onEdit: { _ in }, onClose: {})
            }
            .environment(\.colorScheme, swiftScheme)
            let quickURL = outputDir.appendingPathComponent("event-quick-card-\(schemeLabel).png")
            try renderPNG(view: quickCard, size: CGSize(width: 520, height: 480), appearance: nsAppearance, outputURL: quickURL)
            print("Wrote \(quickURL.path)")

            let editor = EventEditorSheet(store: store, event: sampleEvent, isNew: false)
                .environment(\.colorScheme, swiftScheme)
            let editorURL = outputDir.appendingPathComponent("event-editor-\(schemeLabel).png")
            try renderPNG(view: editor, size: CGSize(width: 580, height: 610), appearance: nsAppearance, outputURL: editorURL)
            print("Wrote \(editorURL.path)")

            let dropdown = ZStack {
                HarborTheme.canvasBackground(swiftScheme)
                CategoryDropdownListPreview(categories: store.activeCategories, selectedID: sampleEvent.categoryID)
            }
            .environment(\.colorScheme, swiftScheme)
            let dropdownURL = outputDir.appendingPathComponent("category-dropdown-\(schemeLabel).png")
            try renderPNG(view: dropdown, size: CGSize(width: 280, height: 320), appearance: nsAppearance, outputURL: dropdownURL)
            print("Wrote \(dropdownURL.path)")

            let datePop = ZStack {
                HarborTheme.canvasBackground(swiftScheme)
                TaskDatePopover(date: .constant(now), hasTime: .constant(false), referenceDate: now)
                    .background(HarborTheme.panelBackground(swiftScheme), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(HarborTheme.borderStrong(swiftScheme), lineWidth: 1)
                    )
            }
            .environment(\.colorScheme, swiftScheme)
            let datePopURL = outputDir.appendingPathComponent("task-date-popover-\(schemeLabel).png")
            try renderPNG(view: datePop, size: CGSize(width: 320, height: 420), appearance: nsAppearance, outputURL: datePopURL)
            print("Wrote \(datePopURL.path)")

            let bdays = BirthdaysSheet(store: store)
                .environment(\.colorScheme, swiftScheme)
            let bdaysURL = outputDir.appendingPathComponent("birthdays-sheet-\(schemeLabel).png")
            try renderPNG(view: bdays, size: CGSize(width: 520, height: 420), appearance: nsAppearance, outputURL: bdaysURL)
            print("Wrote \(bdaysURL.path)")
        }
    }
}

try MainActor.assumeIsolated {
    try mainAsync()
}
