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

    let research = store.createCategory(name: "Research", colorHex: "#8B5CF6")!
    let work = store.createCategory(name: "Work", colorHex: "#3B82F6")!
    let health = store.createCategory(name: "Health", colorHex: "#22C55E")!
    let personal = store.createCategory(name: "Personal", colorHex: "#F59E0B")!

    let deepFocus = store.createLabel(name: "Deep Focus", colorHex: "#6366F1")!
    let quick = store.createLabel(name: "Quick", colorHex: "#14B8A6")!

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
        ("tasks", .tasks, nil),
        ("calendar-week", .calendar, .week),
        ("calendar-month", .calendar, .month),
        ("calendar-agenda", .calendar, .agenda),
        ("timeblocks", .timeBlocks, nil),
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
}

try MainActor.assumeIsolated {
    try mainAsync()
}
