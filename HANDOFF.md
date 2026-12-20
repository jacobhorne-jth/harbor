# Handoff

## Current Status

V1 of Harbor is implemented across `HarborCore`, `HarborUI`, `HarborApp`, `HarborSnapshot`, and `HarborCoreTests`, with sync-readiness schema `v2` in place and the expanded multi-phase roadmap documented in `PROJECT_CONTEXT.md`. All targets build cleanly, all 29 unit tests pass, and Light/Dark UI snapshots have been visually verified.

## Implemented

- **Domain Models (`HarborCore/Models`):** `HarborCategory`, `HarborLabel`, `SyncTombstone`, `RecurrenceRule`, `TaskItem`, `TaskSubtask`, `TaskCompletionRecord`, `CalendarEvent`, `CalendarEventOccurrence`, `TimeBlock`, `AppSettings`, `ColorPreset`, and `HexColorParser`.
- **Domain Engines (`HarborCore/Domain`):** `NaturalDateParser` (dates, times, recurrence phrases), `RecurrenceEngine` (daily/weekly/monthly/yearly, weekday sets, DST-safe, month-end, multi-day all-day), `TodayPlanner`, `CalendarLayout`, `TimeBlockAnalytics`, and `ExportService`.
- **Persistence (`HarborCore/Persistence`):** `SQLiteDatabase` (WAL, foreign keys, transactions), `DatabaseMigrations` (`v1` initial schema + `v2` sync metadata `updated_at` on `categories`/`labels` and `sync_tombstones`), and `HarborRepository` CRUD with automatic tombstone recording on deletion.
- **State (`HarborCore/Store`):** `@MainActor @Observable HarborStore` with undo stack (clearing tombstones when undoing event/block deletions), recurring task completion history, safe category/label deletion, single active time block enforcement, and task-to-calendar linking.
- **Sync Abstraction (`HarborCore/Integrations`):** `CalendarSyncProvider` protocol and honest unconfigured `GoogleCalendarSyncProvider`.
- **macOS UI (`HarborUI` / `HarborApp`):**
  - Collapsible sidebar shell (`Today`, `Calendar`, `Tasks`, `Time Blocks`, `Settings`), keyboard shortcuts, global Quick Add modal, transient undo confirmation toast, and macOS `MenuBarExtra` timer/quick-start popover.
  - **Design System (`HarborTheme` + `HarborPanel.swift`):** Structured minimalism tokens (sidebar/canvas/panel/panel-header/control surface stepping, visible low-contrast 1px borders, modest `8/5/4pt` radii, `1040pt` max content width) plus reusable `HarborPanel`, `HarborStripPanel`, `HarborEmptyState`, and `HarborPanelAction` components.
  - **Today:** Centered structured dashboard on canvas background with date header + quick add, `HarborStripPanel` active time block (hidden when idle), `HarborStripPanel` `Up Next` / `Now` (hidden when idle), and distinct rectangular `HarborPanel` blocks for Tasks (60%, overdue sub-band, anchored inline add footer) and Schedule (40%, all-day sub-band, chronological rows, deliberate empty state with `New event`).
  - **Tasks:** Inbox, Today, Upcoming, `Have to Do`, `Want to Do`, per-category views, Completed history (including recurring records), recoverable Trash, inline natural-language creation, drag-and-drop reordering, right-click context menus (move list, assign category, priority, track, schedule via `ScheduleTaskSheet`, delete/restore), search, label filtering, full task editor.
  - **Calendar:** Day, Week (default), Month, and Agenda views; all-day/multi-day strip; current-time indicator behind opaque event cards; overlapping column layout; click/drag create, drag reschedule, bottom-edge resize (15-minute snaps); right-click event context menu; category visibility filters; linked task completion.
  - **Time Blocks:** Start sheet with user-defined categories and task/event links; live active tracking persisted across restarts; edit sheet with separate elapsed and 15-minute adjusted duration plus quick Reset button; manual retrospective logging; Day/Week/Month/Custom analytics with category breakdowns and Swift Charts daily bars.
  - **Settings:** Category management (create, rename, reorder, preset + custom color picker, archive, safe delete), label management, Light/Dark/System theme, calendar preferences, honest Google Calendar sync status, and JSON export.
- **Visual Snapshot Tool (`HarborSnapshot`):** Offscreen PNG renderer for all views in Light and Dark modes.

## Partially Implemented

- None within V1 local scope. Future modules (Phases 2–5: iOS, widgets, `CKSyncEngine` sync, global capture/inbox, Shopping/Wish List, Docs/Ideas, Habits/Goals, Workouts, Journaling, Birthdays, Meals, Sleep, Spending, Screen Time, Timeline, Insights) are intentionally documented only and not implemented prematurely.

## Known Bugs & Limitations

- Google Calendar sync is intentionally unconfigured (no OAuth client credentials or Keychain flow bundled).
- Cross-device sync (`CKSyncEngine` + CloudKit private DB) is evaluated and schema-ready (`v2` tombstones + `updated_at`) but not yet wired to an Apple developer/iCloud container.
- Full Xcode is not installed in the current environment; `swift test` uses explicit Command Line Tools framework paths documented in `README.md`.

## Next Steps

1. Apply `HarborPanel` structured-minimalism styling consistently to `Tasks`, `Time Blocks`, `Settings`, and `Calendar` chrome.
2. Wire CloudKit/`CKSyncEngine` sync and prepare an Xcode project wrapper for iOS companion and WidgetKit targets sharing `HarborCore` (Phase 2).
3. Wire Google Calendar OAuth 2.0 + Keychain token storage when credentials are supplied.
4. Keep future phases strictly gated behind the roadmap in `PROJECT_CONTEXT.md`.

## Recent Changes

- Fixed a crash when dismissing `QuickEventPopover` by replacing force-unwrapped `Binding($pendingCreation)` with a safe non-force-unwrapping binding.
- Fixed calendar column and hour alignment by locking Day Header, All-Day strip, and scrollable grid widths via preference keys (accounting for macOS scrollbars).
- Drew full-height vertical column borders across the All-Day/Tasks strip and capped collapsed rows at 2 items with a `+N more` / `Show less` toggle.
- Fixed `7 AM` top clipping by switching `ScrollViewReader` anchors to unique string IDs positioned slightly above each target hour line.
- Adjusted `hourHeight` (`54pt`), day header proportions, mini-sidebar width/header wrapping (`December 2026` on one line), app sidebar width (`200pt`), and default window size (`1440×860`) for a less compressed layout.

## Verification

- `swift build` succeeded cleanly with zero warnings or errors.
- `swift test` passed 29/29 tests across 7 suites.
- Inspected updated Light/Dark snapshots for Calendar (Week, Month, Popover).
- Rebuilt and ad-hoc signed `build/Harbor.app` with `Assets/AppIcon.icns`.
