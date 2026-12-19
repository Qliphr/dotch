# Contributing to Dotch

Thanks for your interest in Dotch! Bug reports, ideas and pull requests are all welcome.

## Reporting bugs and requesting features

Please use the [issue templates](https://github.com/Qliphr/dotch/issues/new/choose). For bugs, include your macOS version, the Dotch version (Settings → General) and steps to reproduce.

**Before attaching screenshots or task files, remove anything personal** — your real tasks, file paths with your username, other apps in the background.

## Development

Requirements: macOS 14+, Xcode command line tools (Swift 6).

```bash
git clone https://github.com/Qliphr/dotch.git
cd dotch
./build.sh            # builds build/Dotch.app
open build/Dotch.app
```

No Xcode project is needed: Dotch is a Swift package, and `build.sh` assembles and signs the app bundle (ad hoc).

### Project layout

| Path | What's inside |
|---|---|
| `Sources/Dotch/PanelController.swift` | The panel window, its Core Animation morph and keyboard handling |
| `Sources/Dotch/PanelView.swift` | The panel content (SwiftUI) |
| `Sources/Dotch/DotController.swift` | The dot on the screen edge and its menu |
| `Sources/Dotch/TaskStore.swift` | Reading / writing the Markdown task file |
| `Sources/Dotch/Projects.swift` | Projects (one Markdown file each) |
| `Sources/Dotch/SettingsWindow.swift` | Preferences and the settings window |
| `Sources/Dotch/Localization.swift` | English / French strings |
| `Scripts/` | Icon generation and the release script |

### Guidelines

- Keep it simple: Dotch's whole point is low friction. New features should not add steps to capturing an idea.
- Every user-facing string goes through `L("…")`, with its English translation in `Localization.swift`.
- Animations use Core Animation for the shape (smooth even when the app is idle); keep SwiftUI for content.
- Test with an AZERTY and a QWERTY layout when touching shortcuts (match keys by character, not key code).

## Pull requests

1. Fork the repo and create a branch from `main`.
2. Make your change, run `./build.sh`, and try it in the app.
3. Open a pull request describing what changes and why. Screenshots or a short GIF help for UI changes.

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
