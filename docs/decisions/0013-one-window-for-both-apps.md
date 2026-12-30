# 0013. One window for both apps, each with its own preview

Taken 2026-12-30. Stands.

## Context

Starting Blocks and Starting Blocks Notation each had a window script, and 923
lines were the same in both. Every window bug had to be fixed twice, and the
copies had begun to differ by accident.

## Decision

The window is `reascripts/sb_window.lua`, edited here and copied into Notation.
Each app keeps its own script, which people run, and hands the window its name,
its settings section and a preview: a roll here, a page there.

- The window lends the preview a short list of things and calls it back at set
  moments. Only `draw` is required.
- Nothing in the window asks which app it is in.
- Saved settings stay where they were. The two apps keep the text size in
  different places, and each still does.

## Alternatives considered

- **One script with a switch for notation.** Notation's 0001 and 0002 turned
  that down: the page replaces the roll, and neither app carries the other's.
- **Making the settings alike.** It would need code to read the old place for
  ever, and nobody would see a benefit.
- **Splitting the window up further**, into widgets, panels and settings. Each
  extra file is one more to install by hand, and one is enough to share it.

## Consequences

- There is one more file to install. `test_install.lua` fails if a list leaves
  one out.
- A change to the window has to suit both apps.
- Kalibre carries each app's files by name, so it needs `sb_window.lua` added
  to its list when it takes this version, or neither tool opens there.
