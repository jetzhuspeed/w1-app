# w.1

A native macOS writing application designed for flow.

Open. Write. Nothing else.

## Build & Run

```sh
./Scripts/build-app.sh
open build/w.1.app
```

Requires Xcode command line tools (Swift 6+). No third-party dependencies.

## Documents

The product source of truth lives in `docs/`:

- `PRODUCT.md` — vision, principles, scope, non-goals
- `UI_SPEC.md` — interface and interaction model
- `ARCHITECTURE.md` — technical architecture
- `IMPLEMENTATION_PLAN.md` — original step plan (reference)

## Architecture

SwiftUI shell + AppKit `NSTextView` editor, local-first Markdown files.

```
NSTextView → DocumentSession → AutosaveCoordinator → DocumentStore → .md
```

Writing lives in `~/Documents/w.1/` by default. Every document is a plain
`.md` file readable by any editor. No database, no backend, no network.