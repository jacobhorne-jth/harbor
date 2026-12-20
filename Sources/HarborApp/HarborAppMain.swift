import SwiftUI
import AppKit
import HarborCore
import HarborUI

@main
struct HarborApp: App {
    @State private var store: HarborStore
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
                .frame(minWidth: 1020, minHeight: 680)
                .preferredColorScheme(store.settings.appearanceMode.colorScheme)
        }
        .defaultSize(width: 1320, height: 840)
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

                Button("Calendar") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.calendar)
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button("Tasks") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.tasks)
                }
                .keyboardShortcut("3", modifiers: [.command])

                Button("Time Blocks") {
                    NotificationCenter.default.post(name: .harborNavigate, object: HarborSection.timeBlocks)
                }
                .keyboardShortcut("4", modifiers: [.command])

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
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = TimeBlockAnalytics.formatElapsedTimer(active.rawElapsedSeconds(now: context.date))
                    HStack(spacing: 4) {
                        Image(systemName: "record.circle")
                        Text(elapsed).monospacedDigit()
                    }
                }
            } else {
                Image(systemName: "clock")
            }
        }
        .menuBarExtraStyle(.window)
    }
}
