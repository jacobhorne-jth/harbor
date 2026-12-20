# Project Context

## Product Goals

Harbor is a personal productivity and organization application designed to evolve into a personal operating system. V1 focuses exclusively on low-friction daily planning and tracking:

- **Today** — Glancable daily dashboard (Up Next, active time block, Have to Do tasks, today's agenda).
- **Tasks** — Have to Do and Want to Do lists, Inbox, Today, Upcoming, per-category views, Completed history, and recoverable Trash.
- **Calendar** — Day, Week (primary), Month, and Agenda views with interactive scheduling and task links.
- **Time Blocks** — Frictionless actual-time tracking (single active block, persisted start timestamp, 15-minute adjusted duration, history, breakdowns).
- **Shared Categories & Labels** — Centralized color-coded categories and optional labels shared across tasks, events, and time blocks.

## Architecture

Harbor is structured as a zero-dependency Swift 6 Package targeting macOS 14+ (with `HarborCore` also compatible with iOS 17+):

```text
Sources/
  HarborCore/         Pure Swift models, domain engines, SQLite3 persistence, store
    Models/           Stable-ID value types (Category, Label, TaskItem, CalendarEvent, TimeBlock, RecurrenceRule, AppSettings)
    Domain/           NaturalDateParser, RecurrenceEngine, TodayPlanner, CalendarLayout, TimeBlockAnalytics, ExportService
    Persistence/      Database (SQLite3 WAL wrapper), Migrations (versioned schema), HarborRepository
    Integrations/     CalendarSyncProvider protocol & honest unconfigured GoogleCalendarSyncProvider
    Store/            @MainActor @Observable HarborStore coordinating state, undo, and persistence
  HarborUI/           Native SwiftUI views, design tokens, navigation shell, editors
    Theme/            HarborTheme (spacing, typography, semantic surfaces, category color helpers)
    Navigation/       ContentView (NavigationSplitView), SidebarView
    Components/       CategoryBadge, QuickAddSheet, ActiveTimeBlockBar, RecurrencePicker
    Today/            TodayView
    Tasks/            TasksView, TaskRowView, TaskEditorView
    Calendar/         CalendarView, TimeGridView, MonthGridView, AgendaListView, EventEditorSheet
    TimeBlocks/       TimeBlocksView, StartTimeBlockSheet, TimeBlockEditorSheet
    Settings/         SettingsView
  HarborApp/          Thin macOS executable entry point, app menu commands, global shortcuts
  HarborSnapshot/     Offscreen NSHostingView PNG renderer for visual inspection
Tests/
  HarborCoreTests/    Swift Testing suite covering core logic, persistence, and store workflows
scripts/
  build-app.sh        Builds and packages build/Harbor.app
```

## Key Technical Decisions

1. **Native Swift + SwiftUI over web/Electron.** Aligns directly with the goal of a fast native macOS desktop app followed by iOS and WidgetKit sharing the same `HarborCore` package.
2. **Direct SQLite3 over SwiftData.** Works identically with Command Line Tools and Xcode, guarantees explicit versioned migrations, WAL durability, foreign keys, and straightforward JSON export with zero macro or toolchain fragility.
3. **Separate `HarborUI` library target.** Allows both `HarborApp` and `HarborSnapshot` to compile and render identical production views.
4. **Centralized Category and Label references.** Child records store `categoryID: UUID?` and `labelIDs: [UUID]` only. Renaming or recoloring a category updates every module automatically.
5. **Dual task dates.** `scheduledDate` (when to work on it) is distinct from `dueDate` (actual deadline).
6. **Non-destructive completion and trash.** Completing a task records a `TaskCompletionRecord` and sets `completedAt`. Completing a recurring task logs the completion record and advances the task's `scheduledDate`/`dueDate` to its next occurrence while retaining full history. Deletion moves tasks to Trash (`deletedAt`) for recovery or permanent deletion.
7. **Timestamp-based active time tracking.** Only one `TimeBlock` may have `endedAt == nil`. Elapsed time is derived from `now - startedAt`, so active blocks survive restarts automatically. Adjusted duration is stored separately in `adjustedDurationSeconds` without altering original timestamps.
8. **Single-record task/event linking.** Calendar events can store `linkedTaskID: UUID?` (representing a scheduled work session for that task) rather than duplicating task records. Completing the task updates both views.

## Data Models & Schema

Schema versioning lives in `Sources/HarborCore/Persistence/Migrations.swift` using a `schema_migrations` table.

- `categories` — `id`, `name`, `color_hex`, `sort_order`, `is_archived`, `created_at`
- `labels` — `id`, `name`, `color_hex`, `created_at`
- `tasks` — `id`, `title`, `notes`, `list_type`, `category_id`, `label_ids_json`, `scheduled_date`, `scheduled_has_time`, `due_date`, `due_has_time`, `recurrence_json`, `priority`, `subtasks_json`, `sort_order`, `completed_at`, `deleted_at`, `created_at`, `updated_at`
- `task_completion_records` — `id`, `task_id`, `task_title`, `category_id`, `completed_at`
- `calendar_events` — `id`, `title`, `notes`, `location`, `start_at`, `end_at`, `is_all_day`, `category_id`, `label_ids_json`, `recurrence_json`, `reminder_minutes`, `linked_task_id`, `external_source`, `external_id`, `external_updated_at`, `created_at`, `updated_at`
- `time_blocks` — `id`, `activity_name`, `notes`, `category_id`, `label_ids_json`, `started_at`, `ended_at`, `adjusted_duration_seconds`, `linked_task_id`, `linked_event_id`, `created_at`, `updated_at`
- `settings` — `key`, `value_json`

## Design System

- **Typography:** System San Francisco (`Font.title2`, `Font.headline`, `Font.body`, `Font.subheadline`, `Font.caption`), tabular numerals for times and durations.
- **Surfaces:** Native macOS sidebar, window background, subtle hairline dividers (`Color.primary.opacity(0.08)`), minimal surface tinting only for interactive selection and active state.
- **Color Palette:** Neutral chrome in Light and Dark modes; restrained preset palette for user categories (Blue, Indigo, Purple, Teal, Green, Amber, Coral, Slate) plus custom color picker support.
- **Spacing:** 4pt base unit; compact list rows (36–40pt), generous breathing room around primary content without decorative containers.

## Google Calendar Integration Requirements

`CalendarSyncProvider` defines `fetchChanges(since:)`, `pushEvent(_:)`, and `deleteEvent(externalID:)`. `GoogleCalendarSyncProvider` currently reports `.notConfigured` until:

1. An OAuth 2.0 client ID for desktop macOS is registered in Google Cloud Console with the Calendar API enabled.
2. Secure token storage is wired to macOS Keychain (`Security.framework`).
3. A local loopback/custom URL scheme callback completes authorization without committing secrets.

## Deferred Features & Explicit Non-Goals (V1)

- macOS menu bar extra (`MenuBarExtra`) beyond basic architecture hooks.
- Global system-wide hotkeys outside the active app window.
- iOS companion target and WidgetKit home screen widgets (core layer is prepared).
- Cloud sync / multi-device replication.
- Live Google Calendar OAuth sync (requires user credentials).
- Notes, journaling, habits, finances, bookmarks, or other future OS modules.
