# Handoff

## Current Status

V1 of Harbor is implemented across `HarborCore`, `HarborUI`, `HarborApp`, `HarborSnapshot`, and `HarborCoreTests`, with sync-readiness schema `v5` (including `habits`, `habit_entries`, `shopping_items`, `wish_list_items`, and `birthdays`) in place and the expanded multi-phase roadmap documented in `PROJECT_CONTEXT.md`. All targets build cleanly, all 44 unit tests pass, and Light/Dark UI snapshots have been visually verified.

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

- Added offline US federal holidays and common observances (`USHolidays`), schema `v5` `birthdays` table with `BirthdaysSheet` (keeping full name and optional birth year inputs while displaying first name only and no age on calendar entries), `Holidays` and `Birthdays` toggles in `CalendarMiniSidebar` and `SettingsView`, rendering across Week/Month/Agenda views, JSON export support, and `BirthdayHolidayTests`.
- Removed visible top/bottom resize pill bars on calendar events while preserving invisible `8pt` drag-to-resize hit zones, added custom 4-arrow move cursor (`HarborCursors`) with draggable `EventQuickCard` and `QuickEventPopover` popups, and enforced pointing-hand cursors on task rows and popup buttons.
- Added editable habit `Start date` (`createdAt` persisted on update), retroactive pre-start avoidance cycling (clean first), explicit `Clean` / `Slipped` / `Rest / Skip` buttons in `HabitDayEditorSheet`, and unit tests verifying midnight auto-completion for avoidance habits.
- Added automatic live minute clock in `ContentView` (refreshing on wake, midnight, and system clock changes) and propagated `effectiveNow` to all views while preserving fixed `nowReference` for `HarborSnapshot`.
- Extracted shared `CategoryMention` / `CategoryMentionStrip` for inline `@category` autocomplete (`Tab` fill, click, and `Return` apply) in both `TaskQuickComposer` and `TaskEditorView`, auto-focused the expanded composer immediately on click, and kept `TaskRowView` hover action bars open while category/date popovers are active.
- Removed the redundant `Have to Do` row from `TasksView`'s sidebar (everything defaults to `Have to Do`, so `Today`, `Upcoming`, and `Inbox` show default tasks while `Want to Do` remains separate), reordered the top group to `Today`, `Upcoming`, `Inbox`, and defaulted `TasksView` to `Inbox`.
- Added a current-time red indicator line and clearly faded past event blocks (legible in both Light and Dark modes) to `TodayView`'s Schedule panel.
- Implemented `Lists` module containing **Shopping List** (multi-list filter pills, zero-friction entry, optional quantity/store/category, purchase history with one-click `Re-add`) and **Wish List** (clickable links, optional price/priority/notes/category, recoverable purchased list), backed by schema `v4` (`shopping_items`, `wish_list_items`, sync tombstones, JSON export), sidebar `⌘6`, and unit tests.
- Matched calendar event colors to the user's reference (`#9D7BAD` / `#6F72BD` soft-lifted opaque tones with consistent crisp dark ink `#131418`, zero white text), added native AppKit `HarborCursor` rects (`pointingHand` hover, `closedHand` dragging, `resizeUpDown` on both top and bottom resize edges), fixed drag jitter by running move/top-resize/bottom-resize/draft gestures with `.highPriorityGesture` in `.named("calendarGrid")` coordinate space, and enabled dragging draft preview tiles before saving.
- Implemented `Habits` module (schema `v3` `habits` + `habit_entries`, `HabitAnalytics` with streak/rest-day/avoidance/weekly-frequency logic, `HabitsView` with 7/14/30-day colorful green/yellow/red matrix, `HabitEditorSheet`, sidebar `⌘4`, JSON export, and unit tests), including proportional amber fill bars with ratio labels (`4/8`, `5/8`) on partial squares, `Mark Done` context-menu action, live `value/target` subtitles, and softly faded `30D` percentages.
- Balanced `TodayView`'s right column by stacking a compact interactive `Habits` panel beneath `Schedule` when active habits exist (hiding it when none exist).
- Replaced `TodayView`'s fixed `minHeight: 520` `GeometryReader` wrapper with viewport-bounded panels using `ViewThatFits` + internal `ScrollView` so both `Tasks` and `Schedule` hug short lists tightly while scrolling smoothly with pinned headers and `+ Add a task...` footer on long lists (stacking in a single vertical `ScrollView` on narrow widths).
- Added `today-overflow-light.png` and `today-overflow-dark.png` snapshot renders (18 tasks, 15 events) to `HarborSnapshot`.
- Restored `Assets/AppIcon-1024.png` and `Assets/AppIcon.icns` to the original dark slate background (`#242B35`), scaled cleanly from the high-resolution source with a smaller centered filing cabinet (`55.6% × 63.6%`, center `(510.5, 511.5)`).
- Unified calendar hour ticks and horizontal grid lines into a single path per hour in `TimeGridView` and aligned day-header ticks via shared `colWidth` overlay math.
- Fixed a 99% CPU launch hang caused by `TimelineView(.periodic)` inside `MenuBarExtra`'s `label:` triggering a synchronous `MenuBarExtraController.updateButton` layout loop on macOS 27.2; replaced it with a lightweight `1s` `.task` ticker and plain monospaced timer text.
- Added `HarborAppDelegate` local key monitor so a single `Esc` tap in macOS full screen dismisses open overlays (`EventQuickCard`, `QuickEventPopover`, inline `TaskQuickComposer` via `.harborDismissOverlay`) instead of exiting full screen; holding `Esc` for `0.65s` exits full screen cleanly, while sheets/dialogs keep native `Esc` behavior.
- Moved category creation and management out of `SidebarView` into `TasksView`'s scrollable `CATEGORIES` sidebar section (`+` button, clickable color dots, right-click Edit/Color/Archive/Delete), removed the search bar and redundant inner panel header from `TasksView`, anchored `+ Add task` at the bottom of every active list (auto-defaulting category/date per filter, leaving `Have to Do` uncategorized), added `@category` autocomplete and `in two days` / `in a week` parsing (`NaturalDateParserTests`), updated `Inbox` (all active), `Today` (dated <= today), and `Upcoming` (all dated), and applied unified Todoist date colors (overdue red, today green, tomorrow amber, 2+ days purple) via `HarborTheme.taskDateColor`.
- Switched `TodayView`'s `Schedule` panel to solid duration-weighted calendar event blocks matching true category colors with crisp `#131418` dark ink, `NOW` highlight ring, single-line timestamps, and click-to-open `EventQuickCard`.
- Upgraded `HarborCursor` to WindowServer-backed SwiftUI `.pointerStyle` on macOS 15+ (`.grabIdle`, `.grabActive`, `.frameResize`, `.link`) with `NSTrackingArea` fallback on macOS 14; elevated active drag/resize/draft day columns above neighbors in `TimeGridView`, separated `onTapGesture` from `DragGesture(minimumDistance: 4)` for empty slots, and added top/bottom resize handles to draft `previewTile` events.
- Removed task priority UI (`TaskQuickComposer`, `TaskEditorView`, `TaskRowView`, `TasksView`, `TodayView`, `QuickAddSheet`, `MenuBarPopoverView`) so tasks stay organized solely by `Have to Do` / `Want to Do` (`Today` remains `Have to Do` only; Wish List priority stays intact).
- Added Todoist-style `TaskDatePopover` (Today, Tomorrow, This weekend, Next week, No date, inline mini calendar, optional Time toggle) and `TaskQuickComposer` (live natural-language preview, Date/Deadline/colored Category/Priority chips) in `TasksView` and expandable in `TodayView`, plus 1-click inline Date and colored Category popovers on `TaskRowView`.
- Fixed `HabitAnalytics.currentStreak` so explicitly backfilled days logged *before* a habit's `createdAt` timestamp (e.g., logging Saturday after midnight on Sunday) count immediately toward daily and weekly streaks; added regression test `backfillingBeforeCreatedAtCountsTowardStreak`.
- Fixed `HabitAnalytics.currentStreak` so explicitly backfilled days logged *before* a habit's `createdAt` timestamp (e.g., logging Saturday after midnight on Sunday) count immediately toward daily and weekly streaks; added regression test `backfillingBeforeCreatedAtCountsTowardStreak`.
- Rewrote `HabitsView` to a minimal focused layout: removed redundant inner header, legend strip, `7/14/30 Days` range picker, table headers, and `30D` column; each row now shows a one-click today check/progress ring, habit name (with only active progress like `5/8` or `0/4 wk`), a crisp 7-day history strip (`< >` / `Today` week navigation and full right-click entry editing), and the streak.
- Locked `TodayView` desktop `Tasks`, `Schedule`, and `Habits` into fixed, full-height aligned boxes (`fillsHeight` on `HarborPanel`, eliminating the floating gap above `Habits`) and filtered Today's `Habits` panel to uncompleted habits only (`.pending`, `.partial`, `.missed`), showing a quiet `All done for today` state when finished.
- Fixed `HarborTheme.eventFillColor` to use each category's true color directly (removing the saturation cap and 22% white blend that turned red into dusty pink), so calendar tiles, quick-card swatches, sidebar checkboxes, and category pickers match 1:1 with crisp `#131418` dark ink.
- Hid redundant `Today` scheduled date labels in `TaskRowView` on `TodayView` and the `Tasks` Today filter (preserving overdue dates, times, and hard deadline indicators).
- Added `EventQuickCard` (Google-Calendar-style event click card with explicit **Edit event** button, **Track**, **Delete**, **Close**, instant colored category dropdown/chips, and inline label toggling/`+ Label`), redesigned `EventEditorSheet` with icon-led rows, and replaced all plain category `Picker`s across Harbor (`QuickEventPopover`, `EventEditorSheet`, `TaskEditorView`, `TimeBlockEditorSheet`, `HabitEditorSheet`, `ListItemEditorSheets`, `QuickAddSheet`) with a reusable color-coded `CategoryPicker` popover and inline `NewLabelPopover`.
- Added collapsible **`Categories`** dropdown section in `SidebarView` (persisted expanded state, `+` quick create, clickable color dot opening `CategoryColorPopover`, row click opening `NewCategorySheet` in edit mode with rename/color/archive/delete, and right-click context menu).
- Added reusable `NewCategorySheet` (8 presets, custom macOS `ColorPicker`, `#HEX` field, and live calendar-tile preview), wired to a `+` button on `Categories` in `CalendarMiniSidebar` and a `New category…` option in `QuickEventPopover`.
- Added historical habit editing: `< >` / `Today` period navigation in `HabitsView` to browse past weeks/months, plus right-click **`Edit entry…`** (`HabitDayEditorSheet`) for setting exact values, `Done` / `Rest / Skip` / `Slipped`, notes, or clearing any day, and explicit `Mark Missed` for avoidance habits; verified via unit test that backfilling missed past days immediately restores streaks and live completion rates.

## Verification

- `swift build` succeeded cleanly with zero warnings or errors.
- `swift test` passed 44/44 tests across 10 suites.
- Inspected updated Light/Dark snapshots for Today, Tasks, Calendar (Week, Month, Birthdays Sheet).
- Rebuilt and ad-hoc signed `build/Harbor.app` with `Assets/AppIcon.icns`.
