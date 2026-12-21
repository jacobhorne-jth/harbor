# Project Context

## Product Goals & Philosophy

Harbor is a strictly personal, single-user operating system for organizing, remembering, tracking, and reflecting on one person's life. Its single purpose is reducing cognitive load:

- Capture anything with minimal effort (no required classification, labels, or titles for unstructured thoughts).
- Organize information when necessary, not necessarily at capture time.
- Surface relevant information at the appropriate time (keep `Today` actionable and calm).
- Collect useful historical data without duplicate manual entry (**capture once, use everywhere**).
- Preserve simplicity as modules grow; avoid multi-user, collaboration, team, or subscription infrastructure.

## Current V1 Scope

V1 focuses exclusively on five areas:

- **Today** — Glancable daily dashboard (Up Next, active time block, `Have to Do` tasks, today's agenda).
- **Tasks** — `Have to Do` and `Want to Do` lists, Inbox, Today, Upcoming, per-category views, Completed history, and recoverable Trash.
- **Calendar** — Day, Week (primary), Month, and Agenda views with interactive scheduling and task links.
- **Time Blocks** — Frictionless actual-time tracking (single active block, persisted start timestamp, 15-minute adjusted duration, history, breakdowns).
- **Shared Categories & Labels** — Centralized color-coded categories and optional labels shared across tasks, events, and time blocks.

## Architecture

Harbor is a zero-dependency Swift 6 Package targeting macOS 14+ (`HarborCore` also targets iOS 17+ for mobile and WidgetKit reuse):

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
    Navigation/       ContentView (collapsible sidebar shell), SidebarView
    Components/       CategoryBadge, QuickAddSheet, ActiveTimeBlockBar, RecurrencePicker, MenuBarPopoverView, HarborPanel
    Today/            TodayView
    Tasks/            TasksView, TaskRowView, TaskEditorView, ScheduleTaskSheet
    Calendar/         CalendarView, TimeGridView, MonthGridView, AgendaListView, EventEditorSheet
    TimeBlocks/       TimeBlocksView, StartTimeBlockSheet, TimeBlockEditorSheet
    Settings/         SettingsView
  HarborApp/          Thin macOS executable entry point, menu commands, MenuBarExtra timer, keyboard shortcuts
  HarborSnapshot/     Offscreen NSHostingView PNG renderer for Light/Dark visual inspection
Tests/
  HarborCoreTests/    Swift Testing suite covering core logic, persistence, and store workflows
scripts/
  build-app.sh        Builds and packages build/Harbor.app
```

## Key Technical Decisions

1. **Native Swift + SwiftUI over web/Electron.** Aligns with the goal of a fast native macOS desktop app followed by iOS and WidgetKit sharing `HarborCore`.
2. **Direct SQLite3 over SwiftData.** Works identically with Command Line Tools and Xcode, guarantees explicit versioned migrations, WAL durability, foreign keys, and straightforward JSON export with zero macro or toolchain fragility.
3. **Separate `HarborUI` library target.** Allows `HarborApp` and `HarborSnapshot` to compile and render identical production views.
4. **Centralized Category and Label references.** Child records store `categoryID: UUID?` and `labelIDs: [UUID]` only. Renaming or recoloring a category updates every module automatically.
5. **Dual task dates.** `scheduledDate` (when to work on it) is distinct from `dueDate` (hard deadline).
6. **Non-destructive completion and trash.** Completing a task records a `TaskCompletionRecord` and sets `completedAt`. Completing a recurring task logs the completion record and advances its dates while retaining history. Deletion moves tasks to Trash (`deletedAt`).
7. **Timestamp-based active time tracking.** Only one `TimeBlock` may have `endedAt == nil`. Elapsed time derives from `now - startedAt`, so active blocks survive restarts. Adjusted duration is stored separately in `adjustedDurationSeconds` without altering original timestamps.
8. **Explicit cross-module linking over duplication.** Calendar events store `linkedTaskID: UUID?` instead of duplicating tasks. Future modules follow the same rule (e.g., workouts reference a `TimeBlock`; purchased wish list items optionally create a `SpendingRecord`).
9. **Domain-specific models.** Do not force distinct domains (documents, workouts, meals, sleep, spending, tasks) into one generic "item" table. Share IDs, categories, labels, attachments, and sync metadata instead.

## Synchronization Strategy & Evaluation

Cross-device sync (macOS, iOS, widgets) is a foundational single-user requirement rather than an afterthought.

### Recommended Approach

- **Primary candidate:** Apple **CloudKit private database via `CKSyncEngine`** (iOS 17+ / macOS 14+), keeping local **SQLite3** as the immediate source of truth.
  - Zero server hosting or account management (uses the user's existing iCloud account).
  - End-to-end friendly, supports silent push notifications for near-instant connected-device updates, and handles offline queuing natively.
  - `CKAsset` supports meal photographs, sleep/screen-time screenshots, receipts, and document attachments without bloating the SQLite database.
- **Alternative evaluated:** Self-hosted REST/CRDT backend — adds deployment, auth, backup, and security overhead unnecessary for a single-user Apple-native app.

### Required Sync Semantics (Design Constraints)

- **Stable UUID primary keys** and explicit `updatedAt` timestamps on every syncable table (added via schema migration when enabling sync).
- **Tombstone deletions** (`deletedAt` or a `sync_tombstones` table) so offline deletions propagate reliably instead of resurrecting deleted records.
- **Conflict resolution:** Per-record last-write-wins (using server-ordered modification metadata / `updatedAt`) for scalar fields, set-union/ID-deduplicated merges for tag/label collections, and deterministic deduplication keys for imported records (e.g., bank/financial transactions, sleep exports).
- **Active time blocks across devices:** Enforce at most one running block (`endedAt == nil`) across synced devices; if two devices start blocks while offline, surface the overlap clearly or close the earlier block by start timestamp without discarding recorded intervals.
- **Media & sensitive data:** Store photos/screenshots/receipts outside the SQLite row payload (content-addressed local files synced via `CKAsset` or encrypted object storage) and treat financial, health, and journal data as sensitive personal data.
- **Offline durability & backup:** Every interaction commits locally first; JSON export remains supported and can evolve into full encrypted archive export (metadata + attachments).

## Data Models & Schema (V1)

Schema versioning lives in `Sources/HarborCore/Persistence/Migrations.swift` using `schema_migrations` (`v6` current).

- `categories` — `id`, `name`, `color_hex`, `sort_order`, `is_archived`, `created_at`, `updated_at`
- `labels` — `id`, `name`, `color_hex`, `created_at`, `updated_at`
- `tasks` — `id`, `title`, `notes`, `list_type`, `category_id`, `label_ids_json`, `scheduled_date`, `scheduled_has_time`, `due_date`, `due_has_time`, `recurrence_json`, `priority`, `subtasks_json`, `sort_order`, `completed_at`, `deleted_at`, `created_at`, `updated_at`
- `task_completion_records` — `id`, `task_id`, `task_title`, `category_id`, `completed_at`
- `calendar_events` — `id`, `title`, `notes`, `location`, `start_at`, `end_at`, `is_all_day`, `category_id`, `label_ids_json`, `recurrence_json`, `reminder_minutes`, `linked_task_id`, `external_source`, `external_id`, `external_updated_at`, `created_at`, `updated_at`
- `time_blocks` — `id`, `activity_name`, `notes`, `category_id`, `label_ids_json`, `started_at`, `ended_at`, `adjusted_duration_seconds`, `linked_task_id`, `linked_event_id`, `created_at`, `updated_at`
- `settings` — `key`, `value_json`
- `sync_tombstones` — `entity_type`, `record_id`, `deleted_at` (tracks hard deletions for future cross-device sync propagation; cleared automatically on undo)
- `habits` — `id`, `name`, `kind`, `target_value`, `unit`, `category_id`, `scheduled_weekdays_json`, `sort_order`, `is_archived`, `created_at`, `updated_at`
- `habit_entries` — `id`, `habit_id`, `day_key` (`YYYY-MM-DD`), `value`, `is_skipped`, `is_failed`, `notes`, `updated_at` (`UNIQUE(habit_id, day_key)`)
- `shopping_items` — `id`, `name`, `quantity`, `store_name`, `list_name`, `category_id`, `purchased_at`, `created_at`, `updated_at`
- `wish_list_items` — `id`, `name`, `url_string`, `price`, `notes`, `priority`, `category_id`, `purchased_at`, `created_at`, `updated_at`
- `birthdays` — `id`, `name`, `month`, `day`, `birth_year`, `notes`, `created_at`, `updated_at` (displayed on calendar as first name only with no age)
- `capture_items` — `id`, `text`, `source`, `processed_at`, `processed_target`, `processed_record_id`, `created_at`, `updated_at` (unstructured text/voice quick-capture inbox)

## Design System

Structured minimalism with a warm, non-stock desktop aesthetic and comfortable reading/input scale.

- **Accent & Identity:** Deep Harbor Ink primary controls (`#1C1C1F` in Light with `#FAF9F7` text, `#EEECE9` in Dark with `#161618` text) — intentionally avoids stock OS system blue. Muted editorial status tones (`#C94A3F` overdue, `#C67F17` warning, `#3C5D7D` slate).
- **Surface Hierarchy (`HarborTheme`):**
  - Light (warm paper): sidebar `#F0EFEA`, canvas `#F6F5F1`, panel `#FFFFFF`, panel header `#FAF9F6`, control `#F2F1EC`.
  - Dark (obsidian): sidebar `#0F0F11`, canvas `#141416`, panel `#1B1B1E`, panel header `#212125`, control `#27272B`.
- **Borders:** Visible low-contrast 1px borders (`border`: `0.11`, `borderSubtle`: `0.07`, `borderStrong`: `0.19–0.20`).
- **Scale & Geometry:** `sidebarWidth: 244`, `panelHeaderHeight: 46`, `controlHeight: 34`, `inputHeight: 40`, `contentMaxWidth: 1140`, modest radii (`panelRadius: 8`, `controlRadius: 6`, `chipRadius: 4`), `14.5–15pt` body rows, `27pt` page headings, `64pt/hour` calendar grid, `20pt` checkboxes.
- **Custom Components (`HarborPanel.swift`):** `HarborPanel`, `HarborStripPanel`, `HarborEmptyState`, `HarborPanelAction`, `HarborPrimaryButtonStyle`, `HarborSecondaryButtonStyle`, `HarborSegmentedControl`, `HarborInputBox`.
- **Scaling constraint:** New modules must **not** be automatically added to `Today`, must **not** generate redundant dashboards, and must remain behind dedicated navigation or universal search.

## Cross-Module Relationship Principles

Future modules connect explicitly through stable UUID references rather than duplicating data:

- **Workouts → Time Blocks / Habits:** Completing a workout references its linked `TimeBlock` and contributes automatically to gym/duration habits and related goals.
- **Wish List → Spending:** Marking a wish list item purchased optionally creates a linked `SpendingRecord`.
- **Shopping → Spending:** Shopping trips can link to a receipt/spending record; checked items stay in recoverable purchase history.
- **Universal Inbox → Tasks / Docs / Lists:** Unstructured captures can be promoted into tasks, documents, shopping items, wish list items, or journal entries without retyping.
- **Calendar ↔ Tasks ↔ Time Blocks:** Scheduled work sessions link to tasks; actual tracked blocks link to tasks and/or calendar events.
- **Unified Historical Timeline:** Strictly a derived query across existing domain tables for a selected date — never a duplicated storage table.

## Google Calendar Integration Requirements

`CalendarSyncProvider` defines `fetchChanges(since:)`, `pushEvent(_:)`, and `deleteEvent(externalID:)`. `GoogleCalendarSyncProvider` currently reports `.notConfigured` until:

1. An OAuth 2.0 client ID for desktop macOS is registered in Google Cloud Console with the Calendar API enabled.
2. Secure token storage is wired to macOS Keychain (`Security.framework`).
3. A local loopback or custom URL scheme callback completes authorization without committing secrets.

## Phased Product Roadmap

Do not implement future-phase modules prematurely. Each phase must preserve minimalism and build on shared `HarborCore` foundations.

### Phase 1 — V1 Core (Current)
- Tasks, Calendar, Time Blocks, Today dashboard, shared Categories & Labels, local SQLite3 persistence, JSON export, and visual polish.
- Sync schema readiness (tombstones, `updated_at`, conflict semantics) and V1 interaction refinements.

### Phase 2 — Capture, Mobile & Everyday Lists
- Native iOS companion app sharing `HarborCore`, WidgetKit widgets (Today tasks, next event, active/quick-start time block, shopping list, quick capture, meal photo shortcut), and macOS menu bar utility + global shortcut.
- CloudKit/`CKSyncEngine` cross-device synchronization with offline queuing and `CKAsset` attachment sync.
- **Global Capture & Universal Inbox:** Capture tasks, thoughts, ideas, notes, links, images, shopping items, wish list items, and journal entries without mandatory fields (via macOS shortcut, menu bar, mobile share menu, widgets).
- **Shopping List:** Fast entry (name only required), optional quantity/store/category, multiple lists, purchase history, quick re-add, widget check-off.
- **Wish List:** Optional links/prices/images/notes/priorities, share-menu capture, purchase history, optional spending record link.
- **Docs & Idea Inbox:** Lightweight nested pages/folders, Markdown/rich text (headings, lists, tables, checklists, code blocks), attachments, inter-doc links, categories/labels, search; separate lightweight Idea Inbox (topic-organized docs vs. unstructured capture).

### Phase 3 — Habits, Goals, Workouts & Reflection
- **Habits:** Boolean, count, quantity, duration, avoidance (only marked complete after period ends), and weekly frequency conditions; schedules, streaks, rest/skipped days, historical corrections, widget logging, and derived progress from recorded activity (e.g., workouts).
- **Goals:** Optional target dates, measurable targets, milestones, progress records, linked tasks/habits/projects/docs/activity.
- **Gym & Workout Tracking:** Custom splits, exercise library + custom exercises, templates, sets/reps/weights/units, previous performance, progression, PRs, history; linked directly to a `TimeBlock` (no duplicate time records) and feeding habits/goals.
- **Journaling:** Chronological (multiple entries/day), text, photos/attachments, optional mood/reflection (never required), search.
- **Birthdays & Personal Reminders:** Annual recurring calendar dates, advance reminders, optional notes/contact reference, surfaced gently without cluttering `Today`.

### Phase 4 — Health, Finance & Usage Tracking
- **Meals & Nutrition:** Photo-first chronological history with three optional logging tiers (quick photo + timestamp, basic protein/calories, detailed ingredients/macros); clearly distinguish estimated vs. verified values; no prescriptive/restrictive defaults; secure photo storage.
- **Sleep:** Wearable-agnostic model (start, wake, duration, optional stages/awakenings/subjective quality, source, original import/screenshot); manual + screenshot upload first with user verification of extracted values; consistent overnight day attribution.
- **Spending:** Amount, currency, merchant, timestamp, category, notes, optional receipt photo; monthly summaries, breakdowns, recurring expenses, imports with duplicate prevention, sensitive-data protections.
- **Screen Time & Communication:** Manual/screenshot imports (total, optional app/category breakdown) kept **strictly separate** from tracked `TimeBlock` duration (never summed as non-overlapping time); lightweight follow-up tracking for unread/unanswered messages without brittle or unauthorized private-message access.

### Phase 5 — Timeline, Insights & Automation
- **Unified Historical Timeline:** Derived daily view combining calendar events, completed tasks, time blocks, workouts, meals, sleep, spending, habit completions, and journal entries — separate from the action-oriented `Today` view.
- **Personal Insights:** Date-range and category exploration for time spent, planned vs. actual, activity patterns, habit consistency, workout progression, sleep, screen time, spending, and meal history. No arbitrary productivity scores, health judgments, or pseudo-scientific metrics; distinguish correlation from causation.
- **Additional integrations and automation** as warranted by real usage.

## Explicit Non-Goals

- Multi-user accounts, sharing, team workspaces, permissions, or subscription billing.
- Full Notion-scale database/block complexity in Docs.
- Arbitrary productivity scores, streaks that punish rest days, or health/nutrition judgments.
- Fabricated external sync or unauthorized scraping of private communications.
