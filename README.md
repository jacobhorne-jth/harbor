# Harbor

Harbor is a personal productivity and organization application focused on clarity and low cognitive load. V1 brings together a Today dashboard, tasks, calendar, time blocks, and shared categories and labels in a native macOS application backed by reusable pure-Swift domain and persistence layers.

## Technology Stack

- **Language:** Swift 6 (Swift Package Manager, zero external dependencies)
- **Core (`HarborCore`):** Pure Swift domain models, recurrence engine, natural-language date parser, analytics, SQLite3 persistence with versioned migrations, and `@Observable` store (portable across macOS, iOS, and WidgetKit)
- **UI (`HarborUI` / `HarborApp`):** Native SwiftUI for macOS 14+ (supports Light and Dark mode, SF Symbols, Swift Charts)
- **Testing (`HarborCoreTests`):** Swift Testing framework (`Testing`)
- **Database:** Local SQLite3 database with WAL mode, foreign keys, and explicit schema migrations

## Requirements

- macOS 14.0 or later
- Swift 6 toolchain (Xcode 16+ or Apple Command Line Tools for Swift 6)

## Build and Run

Build all targets:

```bash
swift build
```

Run the desktop application directly:

```bash
swift run HarborApp
```

Package a standalone `.app` bundle at `build/Harbor.app`:

```bash
./scripts/build-app.sh
open build/Harbor.app
```

By default, Harbor stores data in:

```text
~/Library/Application Support/Harbor/harbor.sqlite
```

## Testing

Run the test suite:

```bash
swift test
```

## UI Snapshots

Render offscreen PNG snapshots of the main views in light and dark modes:

```bash
swift run HarborSnapshot --output /tmp/harbor-snapshots
```

## Google Calendar Synchronization

Harbor is designed with a `CalendarSyncProvider` abstraction for external calendar synchronization. Local storage works completely offline with no account required. Direct Google Calendar synchronization requires OAuth 2.0 client credentials and redirect handling, which are not bundled in the repository. See `PROJECT_CONTEXT.md` for integration requirements.
