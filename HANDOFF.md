# Handoff

## Current Status

V1 of Harbor is implemented across `HarborCore`, `HarborUI`, `HarborApp`, `HarborSnapshot`, and `HarborCoreTests`. All core targets build cleanly, all 23 unit tests pass, and Light/Dark UI snapshots have been rendered and refined.

## Implemented

- **Domain Models (`HarborCore/Models`):** `HarborCategory`, `HarborLabel`, `RecurrenceRule`, `TaskItem`, `TaskSubtask`, `TaskCompletionRecord`, `CalendarEvent`, `CalendarEventOccurrence`, `TimeBlock`, `AppSettings`, `ColorPreset`, and `HexColorParser`.
- **Domain Engines (`HarborCore/Domain`):** `NaturalDateParser` (dates, times, recurrence phrases), `RecurrenceEngine`, `TodayPlanner`, `CalendarLayout` (overlapping event column packing), `TimeBlockAnalytics` (15-minute rounding, category breakdowns, daily totals), and `ExportService` (JSON export).
- **Persistence (`HarborCore/Persistence`):** `SQLiteDatabase` (WAL, foreign keys, transactions), `DatabaseMigrations` (versioned schema), and `HarborRepository` CRUD across all entities.
- **State (`HarborCore/Store`):** `@MainActor @Observable HarborStore` with undo stack, recurring task completion history, safe category/label deletion, single active time block enforcement, and task-to-calendar linking.
- **Sync Abstraction (`HarborCore/Integrations`):** `CalendarSyncProvider` protocol and honest unconfigured `GoogleCalendarSyncProvider`.
- **macOS UI (`HarborUI` / `HarborApp`):**
  - Collapsible sidebar shell (`Today`, `Calendar`, `Tasks`, `Time Blocks`, `Settings`), keyboard shortcuts, and global Quick Add modal.
  - **Today:** Date header + quick add, live timestamp-based active time block banner (hidden when idle), `Up Next` / `Now` bar (hidden when idle), 60/40 Tasks and chronological Schedule columns (Have to Do only by default, overdue separated, deduplicated).
  - **Tasks:** Inbox, Today, Upcoming, Have to Do, Want to Do, per-category views, Completed history (including recurring records), recoverable Trash, inline natural-language creation, drag-and-drop reordering, search, label filtering, full task editor with separate scheduled vs. deadline dates, subtasks, and recurrence.
  - **Calendar:** Day, Week (default), Month, and Agenda views; all-day/multi-day strip; current-time indicator behind events; overlapping column layout; click/drag to create, drag to reschedule, bottom-edge resize (15-minute snaps); category visibility filters; linked task completion.
  - **Time Blocks:** Start sheet with user-defined categories and task/event links; live active tracking persisted across restarts; edit sheet with separate elapsed and 15-minute adjusted duration; manual retrospective logging; Day/Week/Month/Custom analytics with category breakdown bars and daily Swift Charts bar chart.
  - **Settings:** Category management (create, rename, reorder, preset + custom color picker, archive, safe delete), label management, Light/Dark/System theme, calendar preferences, honest Google Calendar sync status, and JSON export.
- **Visual Snapshot Tool (`HarborSnapshot`):** Offscreen PNG renderer for all views in Light and Dark modes using seeded in-memory data.

## Partially Implemented

- None within the V1 local scope.

## Known Bugs & Limitations

- Google Calendar sync is intentionally unconfigured (no OAuth client credentials or Keychain flow bundled).
- Full Xcode is not installed in the current environment; `swift test` uses explicit Command Line Tools framework paths documented in `README.md`.
- Calendar multi-day timed event spans display per-day; drag-and-drop between Task list and Calendar grid is handled via the Schedule action rather than cross-pane drag.

## Next Steps

1. Wire Google Calendar OAuth 2.0 + Keychain token storage when credentials are supplied.
2. Add an app icon and optional macOS menu bar extra (`MenuBarExtra`) for quick time-block control.
3. Create an Xcode project wrapper when ready to build iOS companion and WidgetKit targets sharing `HarborCore`.
4. Expand test coverage for edge cases in DST transitions and month-end recurrence.

## Recent Changes

- Implemented `HarborCore` domain models, engines, SQLite3 persistence, migrations, and `HarborStore`.
- Built `HarborUI`, `HarborApp`, and `HarborSnapshot` across all five V1 modules.
- Visual inspection pass refined Dark Mode sidebar opacity, ColorPicker swatch spacing, Today deterministic clock support, event z-order over the current-time indicator, and calendar hour label alignment.
- Updated `README.md` and `HANDOFF.md` with build/test commands and verification results.

## Verification

- `swift build` succeeded cleanly with zero warnings or errors.
- `swift test` passed 23/23 tests across 7 suites in 0.006s.
- All 14 Light/Dark PNG snapshots inspected via `HarborSnapshot`.
- `scripts/build-app.sh` verified packaging `build/Harbor.app`.
