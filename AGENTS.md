# Development Guidelines

Read `HANDOFF.md` and `PROJECT_CONTEXT.md` before making changes to the codebase.

## Product Philosophy

Harbor is a strictly personal, single-user operating system built around one rule: everything has a home, so the user does not have to carry it in their head.

- **Capture once, use everywhere.** Avoid duplicate manual entry; connect records across modules with explicit UUID references and derive aggregated views from source records.
- **Capture without friction.** Never require categories, labels, prices, titles, or metadata when capturing an unstructured item.
- **Single-user scope only.** Do not build multi-user accounts, collaboration, organizations, sharing permissions, or subscription infrastructure.

V1 covers five areas only: Today, Tasks, Calendar, Time Blocks, and Shared Categories/Labels. Follow the phased roadmap in `PROJECT_CONTEXT.md`; do not implement future modules prematurely or add placeholders for unbuilt modules.

## Design Principles

- Prioritize simplicity, functionality, clarity, consistency, responsiveness, and low cognitive load.
- Use restrained typography, neutral surfaces, subtle hairline separators, and compact layouts.
- Reserve color primarily for user-defined categories and meaningful states (overdue, active, destructive).
- Never rely on color alone to convey meaning; pair category colors with text labels or icons.
- Avoid excessive cards, floating panels, drop shadows, gradients, rounded containers, and decorative chrome.
- Prefer negative space over filler content.
- Support both Light and Dark mode seamlessly using semantic system colors.
- Use SF Symbols consistently across navigation, actions, and status indicators.
- Keep `Today` focused on actionable, immediate information. Do not automatically add new modules or analytics to `Today` or create redundant dashboards.
- Do not introduce arbitrary productivity scores, health judgments, or pseudo-scientific metrics; distinguish correlation from causation in insights.

### Minimal UI Text

Be ruthless about every visible string:

- Do not add explanatory subtitles under obvious headings.
- Do not add descriptions explaining self-explanatory features.
- Do not add welcome messages, greetings, motivational quotes, onboarding copy, or marketing language.
- Do not add decorative badges, section numbers, redundant labels, or placeholder panels for future features.
- Remove any text that does not communicate necessary information or enable an action.

## Architecture Conventions

- Keep `HarborCore` free of `AppKit` and `UIKit` imports so models, business logic, and SQLite persistence remain reusable on iOS, widgets, and extensions.
- Keep views in `HarborUI` thin and focused on rendering and interaction; put scheduling, filtering, recurrence, date parsing, and analytics logic in `HarborCore/Domain`.
- Reference centralized `Category` and `Label` records by stable UUID across modules. Do not duplicate category names or colors on child records.
- Use domain-specific models for distinct concepts (do not force unrelated future modules into a single generic entity table).
- Distinguish planned work dates (`scheduledDate`) from hard deadlines (`dueDate`).
- Store original `startedAt`/`endedAt` timestamps separately from `adjustedDurationSeconds` on `TimeBlock`.
- Keep exactly one active time block at a time and compute elapsed time from persisted timestamps.
- Treat overlapping measurements separately (e.g., screen time vs. active tracked `TimeBlock` duration must never be summed as distinct periods).
- Design new persistent models with stable UUID primary keys, `updatedAt` timestamps, and tombstone-compatible deletion semantics so local-first cross-device sync (CloudKit/`CKSyncEngine`) stays straightforward.
- Store large media attachments (meal photos, screenshots, receipts, doc attachments) outside SQLite row payloads.
- Treat financial, health, sleep, meal, and journal records as sensitive personal data.
- Do not commit credentials, tokens, OAuth secrets, local databases, or generated build artifacts.
- Do not fabricate external sync success or introduce unauthorized access to private messages; report unconfigured integrations honestly.

## Coding Standards

- Follow Swift 6 strict concurrency practices (`Sendable` value types for models and domain services, `@MainActor` on `HarborStore`).
- Prefer explicit, maintainable standard-library and SQLite3 code over unnecessary third-party dependencies.
- Keep types and files focused and readable.
- Handle time zones explicitly using `Calendar` and `TimeZone` parameters where date arithmetic is tested or rendered.

## Testing & Verification

- Write unit tests in `Tests/HarborCoreTests` for domain logic, recurrence, date parsing, persistence, migrations, filtering, analytics, and store operations.
- Run `swift test` and `swift build` before every commit.
- Visually inspect rendered UI changes using `HarborSnapshot` (Light and Dark modes) and perform a simplification pass to remove unnecessary labels, containers, and visual noise.

## Git Commit Requirements

Commit after every meaningful, self-contained milestone. Do not batch unrelated milestones into a single commit.

Every commit message must:

- Contain 7 to 10 words.
- Use clear, professional, imperative phrasing.
- Describe the actual change made.
- Contain no references to generative AI, coding agents, language models, or related tools.

Before committing:

- Inspect `git diff` and `git status`.
- Verify `swift build` and `swift test` pass.
- Ensure no generated artifacts, credentials, or unrelated files are staged.
- Preserve existing history and author metadata; never force-push.

## Maintaining Project Context

- Update `PROJECT_CONTEXT.md` when architecture, data models, design tokens, roadmap, or technical decisions change.
- Update `HANDOFF.md` after every substantial development milestone and before finishing a session.
- Keep `README.md` accurate for build, run, and test instructions.
- Include documentation updates in the corresponding commit.
