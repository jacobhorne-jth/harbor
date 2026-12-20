# Development Guidelines

Read `HANDOFF.md` and `PROJECT_CONTEXT.md` before making changes to the codebase.

## Product Philosophy

Harbor follows a single rule: everything has a home, so the user does not have to carry it in their head.

V1 covers five areas only: Today, Tasks, Calendar, Time Blocks, and Shared Categories/Labels. Keep the architecture extensible for future modules, but do not add speculative features, abstractions, or placeholders for unbuilt modules.

## Design Principles

- Prioritize simplicity, functionality, clarity, consistency, responsiveness, and low cognitive load.
- Use restrained typography, neutral surfaces, subtle hairline separators, and compact layouts.
- Reserve color primarily for user-defined categories and meaningful states (overdue, active, destructive).
- Never rely on color alone to convey meaning; pair category colors with text labels or icons.
- Avoid excessive cards, floating panels, drop shadows, gradients, rounded containers, and decorative chrome.
- Prefer negative space over filler content.
- Support both Light and Dark mode seamlessly using semantic system colors.
- Use SF Symbols consistently across navigation, actions, and status indicators.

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
- Reference centralized `Category` and `Label` records by stable UUID across tasks, calendar events, and time blocks. Do not duplicate category names or colors on child records.
- Distinguish planned work dates (`scheduledDate`) from hard deadlines (`dueDate`).
- Store original `startedAt`/`endedAt` timestamps separately from `adjustedDurationSeconds` on `TimeBlock`.
- Keep exactly one active time block at a time and compute elapsed time from persisted timestamps.
- Do not commit credentials, tokens, OAuth secrets, local databases, or generated build artifacts.
- Do not fabricate external sync success; report unconfigured integrations honestly.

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

- Update `PROJECT_CONTEXT.md` when architecture, data models, design tokens, or technical decisions change.
- Update `HANDOFF.md` after every substantial development milestone and before finishing a session.
- Keep `README.md` accurate for build, run, and test instructions.
- Include documentation updates in the corresponding commit.
