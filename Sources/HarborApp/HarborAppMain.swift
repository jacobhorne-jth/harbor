import SwiftUI
import AppKit
import HarborCore
import HarborUI

@main
struct HarborApp: App {
    @NSApplicationDelegateAdaptor(HarborAppDelegate.self) private var appDelegate
    @State private var store: HarborStore
    @State private var menuBarTickDate: Date = Date()
    @Environment(\.openWindow) private var openWindow

    init() {
        let repository: HarborRepository
        do {
            repository = try HarborRepository.openDefault()
        } catch {
            fatalError("Failed to initialize Harbor database: \(error.localizedDescription)")
        }
        _store = State(initialValue: HarborStore(repository: repository))
    }

    var body: some Scene {
        WindowGroup("Harbor", id: "main") {
            ContentView(store: store)
                .frame(minWidth: 1080, minHeight: 700)
                .preferredColorScheme(store.settings.appearanceMode.colorScheme)
                .task(id: store.activeTimeBlock?.id) {
                    menuBarTickDate = Date()
                    guard store.activeTimeBlock != nil else { return }
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(1))
                        guard !Task.isCancelled, store.activeTimeBlock != nil else { break }
                        menuBarTickDate = Date()
                    }
                }
        }
        .defaultSize(width: 1440, height: 860)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Quick Add") {
                    NotificationCenter.default.post(name: .harborQuickAdd, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command])

                Button("Quick Add (Global)") {
                    NotificationCenter.default.post(name: .harborQuickAdd, object: nil)
                }
                .keyboardShortcut("k", modifiers: [.command])
            }

            CommandGroup(replacing: .undoRedo) {
                Button(store.nextUndoLabel.map { "Undo \($0)" } ?? "Undo") {
                    store.undo()
                }
                .keyboardShortcut("z", modifiers: [.command])
                .disabled(!store.canUndo)
            }

            CommandMenu("Navigate") {
                Button("Today") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.today)
                }
                .keyboardShortcut("1", modifiers: [.command])

                Button("Inbox") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.inbox)
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button("Calendar") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.calendar)
                }
                .keyboardShortcut("3", modifiers: [.command])

                Button("Tasks") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.tasks)
                }
                .keyboardShortcut("4", modifiers: [.command])

                Button("Habits") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.habits)
                }
                .keyboardShortcut("5", modifiers: [.command])

                Button("Time Blocks") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.timeBlocks)
                }
                .keyboardShortcut("6", modifiers: [.command])

                Button("Lists") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.lists)
                }
                .keyboardShortcut("7", modifiers: [.command])

                Divider()

                Button("Settings") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.settings)
                }
                .keyboardShortcut(",", modifiers: [.command])
            }
        }

        MenuBarExtra {
            MenuBarPopoverView(
                store: store,
                onOpenMainWindow: {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                },
                onQuickAdd: {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        NotificationCenter.default.post(name: .harborQuickAdd, object: nil)
                    }
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        } label: {
            if let active = store.activeTimeBlock {
                let elapsed = TimeBlockAnalytics.formatElapsedTimer(active.rawElapsedSeconds(now: menuBarTickDate))
                Text(elapsed)
                    .monospacedDigit()
            } else {
                Image(systemName: "clock")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class HarborAppDelegate: NSObject, NSApplicationDelegate {
    private var keyDownMonitor: Any?
    private var keyUpMonitor: Any?
    private var escapeHoldWorkItem: DispatchWorkItem?
    private let holdDuration: TimeInterval = 0.65

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Prevent single Esc press from exiting macOS full screen; require press-and-hold instead.
        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.keyCode == 53 else { return event }
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard mods.isEmpty else { return event }
            guard let window = NSApp.keyWindow,
                  window.styleMask.contains(.fullScreen),
                  window.attachedSheet == nil,
                  !(window is NSPanel) else {
                return event
            }

            if !event.isARepeat {
                NotificationCenter.default.post(name: .harborDismissOverlay, object: nil)
                self.escapeHoldWorkItem?.cancel()
                let work = DispatchWorkItem { [weak window] in
                    guard let window, window.styleMask.contains(.fullScreen) else { return }
                    window.toggleFullScreen(nil)
                }
                self.escapeHoldWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + self.holdDuration, execute: work)
            }
            return nil
        }

        keyUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { [weak self] event in
            guard let self, event.keyCode == 53 else { return event }
            self.escapeHoldWorkItem?.cancel()
            self.escapeHoldWorkItem = nil
            return event
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        escapeHoldWorkItem?.cancel()
        if let keyDownMonitor { NSEvent.removeMonitor(keyDownMonitor) }
        if let keyUpMonitor { NSEvent.removeMonitor(keyUpMonitor) }
    }
}
