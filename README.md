<p align="center">
  <img src="docs/icon.png" width="128" alt="Dotch icon">
</p>

<h1 align="center">Dotch</h1>

<p align="center">
  <b>A tiny notch on the edge of your Mac screen that catches your ideas while you code.</b><br>
  Hover it, type, <kbd>⏎</kbd>. You're already back in your terminal.
</p>

<p align="center">
  <a href="https://github.com/Qliphr/dotch/releases/latest">Download</a> ·
  <a href="#install">Install</a> ·
  <a href="#works-with-claude-code">Claude Code</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p align="center">
  <a href="https://github.com/Qliphr/dotch/releases/latest"><img src="https://img.shields.io/github/v/release/Qliphr/dotch?label=release&color=2e5a5e" alt="Latest release"></a>
  <a href="https://github.com/Qliphr/dotch/actions/workflows/ci.yml"><img src="https://github.com/Qliphr/dotch/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Qliphr/dotch?color=blue" alt="MIT license"></a>
</p>

<!-- TODO: add a demo GIF here (the dot morphing into the panel) -->
<!-- <p align="center"><img src="docs/demo.gif" width="720" alt="Dotch demo"></p> -->

---

You're deep in a coding session, an idea pops up — a bug to fix, a feature, a refactor. Opening Linear or Notion breaks your flow, so you don't write it down, and it's gone.

**Dotch is the shortest path from "oh, I should…" to written down.** A small black dot lives on the right edge of your screen. Hover it and it morphs into a panel; or press <kbd>⌥</kbd> <kbd>Space</kbd> from anywhere, type, hit <kbd>⏎</kbd>. Done — and the app you were in never lost focus.

## Features

- **Zero-friction capture** — global shortcut or hover, type, <kbd>⏎</kbd>. The panel never steals your app's focus.
- **Plain Markdown** — tasks are `- [ ] lines` in a file you own. Readable by Claude Code, git, Obsidian, any editor.
- **Works with Claude Code** — point a project to a `TODO.md` inside your repo and Claude can read, add and check off tasks. Dotch reloads the file live.
- **Projects** — one Markdown file per project, switch with <kbd>⌃</kbd> <kbd>⇥</kbd> or <kbd>⌘</kbd> <kbd>1…9</kbd>.
- **Keyboard first** — navigate, check, edit, move, delete, copy, all without the mouse.
- **Tags & urgency** — `#ios` becomes a colored pill, a leading `!` marks a task urgent (the dot turns orange).
- **Auto-clean** — done tasks disappear after a delay you choose (1 s to 1 day), dated in Obsidian Tasks format.
- **Work mode** — hide the dot when you're not working (<kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>D</kbd>); a menu bar icon stays available.
- **Native & light** — Swift, AppKit and Core Animation. No account, no server, no tracking. English and French.

## Install

**Download** the latest `Dotch.dmg` from [Releases](https://github.com/Qliphr/dotch/releases/latest), open it and drag **Dotch** to **Applications**.

**Homebrew** (once the tap is published):

```bash
brew install --cask Qliphr/tap/dotch
```

**From source** (macOS 14+, Xcode command line tools):

```bash
git clone https://github.com/Qliphr/dotch.git
cd dotch
./build.sh
open build/Dotch.app
```

Then open **Settings → General → Launch at login**.

## Shortcuts

| Where | Keys | Action |
|---|---|---|
| Anywhere | <kbd>⌥</kbd> <kbd>Space</kbd> | Capture an idea (the panel closes after <kbd>⏎</kbd>) |
| Anywhere | <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>Space</kbd> | Open the list |
| Anywhere | <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>D</kbd> | Toggle work mode (show / hide the dot) |
| Input | <kbd>⏎</kbd> / <kbd>⇧</kbd> <kbd>⏎</kbd> | Add / new line in the task |
| Input | <kbd>↓</kbd> | Go to the list |
| List | <kbd>↑</kbd> <kbd>↓</kbd> | Navigate (hovering a task selects it too) |
| List | <kbd>Space</kbd> | Check / uncheck |
| List | <kbd>⏎</kbd> | Edit |
| List | <kbd>⌫</kbd> · <kbd>⌘</kbd> <kbd>Z</kbd> | Delete · undo |
| List | <kbd>⌘</kbd> <kbd>C</kbd> | Copy the task (paste it into Claude Code) |
| List | <kbd>⌥</kbd> <kbd>↑</kbd> <kbd>↓</kbd> | Move the task |
| Panel | <kbd>⌃</kbd> <kbd>⇥</kbd> · <kbd>⌘</kbd> <kbd>1…9</kbd> | Next project · go to project #n |
| Panel | <kbd>⌘</kbd> <kbd>P</kbd> | Keep the panel open (pin) |
| Panel | <kbd>⌘</kbd> <kbd>,</kbd> | Settings |
| Panel | <kbd>Esc</kbd> | Close |

Global shortcuts can be changed in **Settings → Shortcuts**.

## Works with Claude Code

Each project is a Markdown file. Put one inside your repo and tell Claude about it — for example in `~/.claude/CLAUDE.md`:

```markdown
My ideas and bugs for this project are in ./TODO.md (format `- [ ] task`).
When I say "take the next task", read it, do the first unchecked task, then check it off.
```

Dotch re-reads the file every second, so tasks Claude adds or checks off show up in the panel right away.

File format (compatible with the Obsidian Tasks plugin):

```markdown
# My app

- [ ] !Crash when swiping an empty list #ios
- [ ] Add haptics on the Like button
  a second line of details
- [x] Fix header padding ✅ 2026-12-19
```

## Privacy

Dotch is fully local. Your tasks are files on your disk; nothing is sent anywhere.

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). The app builds with `./build.sh` (Swift Package Manager, no Xcode project needed). Changes are listed in the [CHANGELOG](CHANGELOG.md); security issues go through [SECURITY.md](SECURITY.md).

> **Heads-up:** releases are not notarized yet. The first time you open Dotch, macOS may say it's from an unidentified developer: right-click **Dotch.app** → **Open** → **Open**.

## Credits

The notch look and settings design are inspired by [codenotch](https://github.com/vinzdg/codenotch) (MIT).

## License

[MIT](LICENSE)
