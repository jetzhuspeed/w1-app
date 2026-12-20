# w.1

I hesitate to call w.1 a writing app. It looks like a writing app and
works like a writing app, but it is not a writing app. It is not a note
taker either.

I prefer to call it a tool. A meditation tool. A tool that helps you
deep work — to focus, to remove stress, to focus again.

The goal is better business outcomes: high-quality work, and feeling
better while making it. Helping you write a better article was never
my intent. You can of course write articles with it, and it serves
that purpose well — but that is not where I am coming from.

## What it refuses to add

- **No account.** Open it and write.
- **No autocorrect** and no similar nudges. Each one is a small
  interruption, and interruption is what this tool exists to remove.
- **No AI.** I am not anti-AI; I am intentional. An assistant inside
  the page is one more voice asking for your attention.
- **No cloud of its own.** Your words never leave your computer —
  unless you yourself choose to put the writing folder in a cloud
  drive such as iCloud. Then the files follow your choice, not mine.

## What it is

A native macOS app. One quiet page per day, plain Markdown files on
your disk, autosave without a save button, a sidebar that stays out
of the way, full screen when you want the world gone. Light or dark,
four text sizes, three line spacings. Nothing else.

I hope w.1 brings you five minutes of deep work every day. That's it.

## Thirteen languages, one quiet page

The same page in every interface language w.1 speaks, each holding the
opening of a public-domain classic in its own tongue. Seven in dark,
six in light.

| | | |
|---|---|---|
| ![简体中文 · 三国演义](showcase/zh-Hans-dark.png) | ![繁體中文 · 桃花源記](showcase/zh-Hant-dark.png) | ![日本語 · 吾輩は猫である](showcase/ja-dark.png) |
| ![한국어 · 운수 좋은 날](showcase/ko-dark.png) | ![Русский · Анна Каренина](showcase/ru-dark.png) | ![العربية · ألف ليلة وليلة](showcase/ar-dark.png) |
| ![Deutsch · Die Verwandlung](showcase/de-dark.png) | ![English · Pride and Prejudice](showcase/en-light.png) | ![Français · La Parure](showcase/fr-light.png) |
| ![Español · Don Quijote](showcase/es-light.png) | ![Português · Memórias Póstumas de Brás Cubas](showcase/pt-light.png) | ![Italiano · Pinocchio](showcase/it-light.png) |
| ![Nederlands · Max Havelaar](showcase/nl-light.png) | | |

## Build & Run

```sh
./Scripts/build-app.sh
open build/w.1.app
```

Requires macOS 13 or later and Xcode command line tools (Swift 6+).
No third-party dependencies.

## Files & architecture

SwiftUI shell + AppKit `NSTextView` editor, local-first Markdown.

```
NSTextView → DocumentSession → AutosaveCoordinator → DocumentStore → .md
```

Writing lives in `~/Documents/w.1/` by default; the folder is yours to
move. Every document is a plain `.md` file readable by any editor.
No database, no backend, no network.

## License

The code is MIT — see [LICENSE](LICENSE). Use it, fork it, build on it,
sell it; keep the notice.

The name **w.1**, the icon, and the visual artwork (`Resources/AppIcon.icns`,
`Resources/icon-master.png`, `Resources/icon-source.png`) are not part of
that grant. They are my brand, all rights reserved. A fork ships under
its own name and its own face.