# Changelog

All notable changes to Dotch are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-19

First public release.

### Added
- A notch-shaped dot on the right screen edge that morphs into a task panel (Core Animation spring), with eyes when you hover it.
- Global shortcuts to capture an idea (<kbd>⌥ Space</kbd>), open the list (<kbd>⌥ ⇧ Space</kbd>) and toggle work mode (<kbd>⌃ ⌥ ⌘ D</kbd>), all customizable.
- Tasks stored as plain Markdown (`- [ ]` / `- [x]`), compatible with the Obsidian Tasks done date, reloaded live when edited elsewhere (e.g. by Claude Code).
- Projects: one Markdown file per project, switch with <kbd>⌃ ⇥</kbd> or <kbd>⌘ 1…9</kbd>.
- Keyboard-first list: navigate, check, edit, move, delete with undo, copy; hover selects a task.
- Multi-line tasks (<kbd>⇧ ⏎</kbd>), `#tags` as colored pills, `!` for urgent tasks.
- Automatic clearing of done tasks after a chosen delay (1 second to 1 day).
- Work mode, menu bar icon with the number of tasks, pinned panel (<kbd>⌘ P</kbd>).
- Settings window, English and French interface, launch at login.

[Unreleased]: https://github.com/Qliphr/dotch/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/Qliphr/dotch/releases/tag/v0.1.0
