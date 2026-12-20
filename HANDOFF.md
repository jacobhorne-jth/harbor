# Handoff

## Current Status

Project initialized with Swift Package architecture, git repository, and baseline documentation. No domain models, persistence, or UI views are implemented yet.

## Implemented

- Git repository initialized on `main` with remote `origin` pointing to `https://github.com/jacobhorne-jth/harbor.git`.
- `Package.swift` configured for `HarborCore`, `HarborUI`, `HarborApp`, `HarborSnapshot`, and `HarborCoreTests` with zero external dependencies.
- `.gitignore` configured to exclude build outputs, local SQLite databases, snapshots, and secrets.
- `scripts/build-app.sh` prepared to bundle `build/Harbor.app`.
- Documentation created: `README.md`, `AGENTS.md`, `PROJECT_CONTEXT.md`, and `HANDOFF.md`.

## Partially Implemented

- None.

## Known Bugs & Limitations

- Full Xcode is not installed in this environment; development uses Apple Swift 6.3.1 Command Line Tools and `Testing.framework`.
- Google Calendar synchronization is unconfigured (no OAuth client credentials).

## Next Steps

1. Implement `HarborCore/Models` and `HarborCore/Domain` (natural-language dates, recurrence, Today planner, calendar layout, time-block analytics, export).
2. Implement `HarborCore/Persistence` (SQLite3 wrapper, migrations, repository) and `HarborStore`.
3. Add unit tests in `Tests/HarborCoreTests` and verify with `swift test`.
4. Build `HarborUI` design system, sidebar shell, quick-add, and all five feature areas (Settings/Categories, Tasks, Calendar, Time Blocks, Today).
5. Render and visually inspect Light/Dark snapshots via `HarborSnapshot`, simplify UI, and polish interactions.

## Recent Changes

- Initialized repository structure, build configuration, and project documentation.

## Verification

- Pending first target implementation.
