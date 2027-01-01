# One source for the shared code: a plan

Agreed 2026-12-30, and stages 1 to 4 were done the same day; stage 5 on
2027-01-01, so all of it is done. This is the plan as it was written; the
decision records say what stands: 0013 here, and 0022 and 0023 in Notation.

## The recommendation

Keep both repositories. Make **Starting Blocks the only place the shared files
are edited**, and give Starting Blocks Notation a small tool that copies them
in, and a test that fails if a copy has been changed or is out of date.

It is the pattern the rest of the family already uses: Kalibre has
`tools/update_engines.py` with `engines.json`, and Noterator and Miderator have
`tools/sync_engines.sh`. Notation is the one copy with only a written rule, and
the rule had already slipped: its `sb_place.lua` had a function the original
did not.

## What is shared today

| Files | Starting Blocks and Notation | Also carried by |
| --- | --- | --- |
| `sb_engine.lua` | the same | Kalibre (twice), Noterator, Miderator |
| `sb_midi.lua`, `sb_look.lua` | the same | Kalibre (twice) |
| `sb_place.lua` | the same again since 2.9 and 1.6 | Kalibre has its own version |
| `test_engine`, `test_midi`, `test_place`, `test_look`, `hig_mock`, `run_lua.py` | the same | |
| `plugin/` | the same, bar the name, the codes and `INSTALL.txt` | Kalibre's host is adapted from it |
| The window script | about 920 lines the same, of 987 and 1,118 | Kalibre |

The window is where the cost is. Of the bugs fixed on 30 December, the lost
setting and the missed time signature were both in it, and each had to be
fixed twice.

## Why not the alternatives

- **One repository.** ReaPack links, plugin releases and the paths Kalibre,
  Noterator and Miderator copy from would all have to move. It buys little that
  a checked copy does not.
- **A git submodule.** GitHub's raw links, which ReaPack installs from, and its
  ZIP downloads do not include a submodule's files. Installing would break.
- **One app with a notation switch.** Notation's 0001 turned this down for
  reasons that still hold. Sharing the code does not need it.

## The stages

Each one is useful by itself, and the work can stop after any of them.

### 1. Copies that are checked

- `shared.json` in Notation: the files, the Starting Blocks commit they came
  from, and a checksum for each.
- `tools/sync_shared.py` copies them in and updates it. `--check` compares the
  checksums, with no network, and `tools/test.sh` runs it.

**Done when** editing `sb_engine.lua` in Notation fails its tests with a message
saying where to edit it instead.

### 2. Checks on every pull request

Already written, in Starting Blocks pull request 17 and Notation pull request
12. Bring both up to date and merge them. Without this, stage 1 only helps
whoever remembers to run the tests.

### 3. The plugin branch follows by merging

`CLAUDE.md` says `main` is merged into `plugin`. Lately the changes were made
again there by hand instead, so merging now conflicts in four files in each
repository. All of them are trivial, and taking `main`'s side is right. Do that
merge once, then only ever merge. `plugin` stays a branch: REAPER users
download `main`, and do not need the plugin's source.

**Done when** `git merge main` into `plugin` is clean in both, and differs from
`main` only in the plugin's own files, its workflow, its test, and the pages.

### 4. One window

Move the shared part of the window into `sb_window.lua`: settings, controls,
panels, actions, menu, main loop. Each app's own script keeps its name, title,
settings section and version, and hands over one thing: how to draw the
preview, a roll or a page.

This is the stage with the most benefit and the most risk.

- Settings must keep loading. Notation saves its text size and Light Page in
  the same string as the music; Starting Blocks keeps text size apart.
- It adds a file to both installs, both ReaPack lists, both plugins, and
  Kalibre's `engines.json`.
- The test for it: the interface suites pass with no assertion changed, and
  `tools/preview.lua` records the same widgets before and after.

### 5. The other apps

Noterator and Miderator take the engine from **Notation**. Point them at
Starting Blocks, where it is edited. Kalibre takes each app's files from that
app's `plugin` branch, which stage 3 makes trustworthy, so it needs no change.

## What stays separate

The two apps, their names, their settings, their ReaPack links and plugins;
the piano roll in one, and the engraver, its ink and its symbols in the other.

## To decide

1. **Go as far as stage 4?** Recommended, but only after stages 1 to 3 have
   been through one real change.
2. **Who may change the engine?** Recommended: nobody without running
   Noterator's and Miderator's `tools/try_generators.lua` too. The first version
   of Shuffle would have frozen Random in both, and that check would not have
   caught it, so it needs one more test: two seeds give two orders.
