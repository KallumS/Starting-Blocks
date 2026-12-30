# Stage 4: one window

Approved and built 2026-12-30, in Starting Blocks 2.10 and Notation 1.7. Kalibre
does not have it yet. This is the plan as it was agreed; decision 0013 says what
stands. It fills in stage 4 of [`shared-code-plan.md`](shared-code-plan.md).

## The recommendation

Move the 900 or so lines the two window scripts have in common into
`reascripts/sb_window.lua`, edited in Starting Blocks and copied into Notation
like the other shared files. Each app's own script stays, under its own name,
and keeps only what makes it that app.

Nothing on screen changes, and no saved setting is lost. It is a move, not a
redesign: anything that looks worth improving on the way is left for later.

## What differs today

923 lines are the same, of 987 in Starting Blocks and 1,118 in Notation. Apart
from the header and comments, everything else is one of these:

| | Starting Blocks | Notation |
| --- | --- | --- |
| Name and settings section | `StartingBlocks` | `StartingBlocksNotation` |
| Where Text Size is saved | its own key, `view` | in `state`, with the music |
| Extra saved setting | none | Light Page (`light`) |
| When the block is rebuilt | nothing more | works out the key, drops the old page |
| The preview | the roll | the page |
| Beside the note count | nothing | the Light Page button |
| At start-up | nothing more | makes the font for the staff's figures |
| Extra files loaded | none | `sb_notate`, `sb_draw`, `sb_glyphs` |

## Where each thing goes

**`sb_window.lua`, shared:** the ReaImGui check, loading the shared files, the
colours, text size, settings, every control and panel, the actions, the menu,
the keyboard, the main loop, start and stop.

**`Starting Blocks.lua`:** its header and version, its name, and the roll.
About 100 lines.

**`Starting Blocks Notation.lua`:** its header and version, its name, the page,
the two papers, the pen and the Light Page button. About 230 lines.

The shared file contains neither a roll nor a page, so Notation's 0002 (there
is no roll in it) still holds.

## What an app hands over

```lua
local HERE = ({ reaper.get_action_context() })[2]:match("^(.*[/\\])")

dofile(HERE .. "sb_window.lua")({
  title       = "Starting Blocks Notation",
  section     = "StartingBlocksNotation",
  textSizeKey = nil,            -- "view" in Starting Blocks; nil: kept in `state`
  preview     = function(w)     -- w: what the window lends it, below
    return {
      flags    = { "light" },          -- its own on/off settings, saved in `state`
      start    = function() end,       -- once, when the window is made
      rebuilt  = function() end,       -- each time the block is made again
      draw     = function(block, width) end,
      controls = function() end,       -- beside the note count
    }
  end,
})
```

Only `draw` is required. Starting Blocks gives that and nothing else.

`preview` is a function because the page needs things that exist only once the
window has loaded. `w` lends it `HERE`, `ImGui` (already in the chosen theme),
`E`, `Place`, `st`, `ui`, `SELECTED`, `shade`, `px`, `pick`, `tip`, `flowNext`,
and `w.ctx`, which is set before `start` is called. Nothing else is lent: a
short list is what keeps the two halves from growing together again.

## What must not change

1. **Saved settings.** Same sections, same keys, same order in the string. Text
   Size stays where each app keeps it now. Making them alike would need code to
   read the old place for ever, and nobody would see a benefit.
2. **The action in REAPER.** Script names stay, so toolbar buttons and key
   bindings keep working.
3. **The plugin's hooks.** `Place.dragOut`, `Place.follow` and `Place.HOST` move
   with the code, unchanged.
4. **Differences on screen.** Two are easy to tidy up by accident. The roll
   grows with Text Size and the page does not. The note count is wrapped text
   in one app and part of a row in the other.

## Everywhere the new file has to go

| Where | What changes |
| --- | --- |
| Script headers and READMEs | the install lists: five files become six, nine become ten |
| `index.xml`, both | one more `source` line. **Missing it breaks every ReaPack install.** |
| Notation's `shared.json` | an eleventh file |
| Both plugins | nothing: the build picks up every script in `reascripts/`. An existing build folder must be configured again |
| `test_plugin.lua` | nothing: it already loads whatever the script asks for |
| Kalibre's `engines.json` | one line for each app, in the same commit that updates the scripts. Without it both tools stop opening |
| `CLAUDE.md`, both | "ReaImGui lives only here" becomes two files |
| Decisions | one new record in each repository |

The `index.xml` line is easy to forget, so `tools/test.sh` gains a check: every
file the scripts load is in the header list, the README list and the newest
`index.xml` entry. The last part can only be checked once the release is
pinned, so until then it compares version numbers and says "not pinned yet".

## How we will know nothing changed

- **A full recording, before and after.** `tools/preview.lua` leaves out
  positions and sizes, so it would miss a roll of the wrong height. A temporary
  recorder will write down every ReaImGui call with its arguments: each panel,
  each text size, both papers, audition running and not, a narrow window. Old
  and new must match exactly. (`preview.lua` was run twice on each app and
  repeated exactly.)
- **Old settings.** Settings written by today's versions are loaded by the new
  ones and saved again. The strings must be identical.
- **The interface suites pass with no assertion changed.**
- **The new parts are broken on purpose** to see a test fail: a flag not saved,
  `rebuilt` not called, `start` not called, a file missing from a list.
- **The plugins:** both built, the smoke test run, the pictures compared.
- **Kalibre:** the new files tried in a scratch copy, with its tool test run.
- **REAPER, by you.** The tests use a stand-in for REAPER, so this is the one
  thing they cannot show: open each app with your existing settings, insert,
  export, audition, change Text Size, close with Escape and open it again.

## The order

Before starting: the bug fixes, stage 1 and stage 2 are merged, and `main` has
been merged into `plugin` (stage 3). The bug fixes should have been tried in
REAPER first, so that if something is wrong it is clear which change did it.

1. **Starting Blocks 2.10.** `sb_window.lua` and the smaller script, with the
   recording compared. One pull request. You try it in REAPER, then merge.
2. **Notation 1.7.** `sync_shared.py` brings the window in, and the script is cut
   down to the page. One pull request, tried the same way.
3. **Pin both releases** in `index.xml`, once each is on `main`.
4. **Merge `main` into `plugin`** in both.
5. **Kalibre**, whenever it next takes updates.

It can stop after step 1: Starting Blocks works alone, and Notation carries on
with its own window. If a problem turns up later, reverting that app's pull
request puts it back, and settings work in both directions.

## What it costs

- One more file to install by hand, for anyone not using ReaPack. Someone who
  updates only the main script gets an error naming `sb_window.lua`. The
  README's troubleshooting section will say so.
- A change to the window has to work for both apps. Notation's tests now also
  judge changes made in Starting Blocks, but only once they are synced.
- The page's code reaches the window through `w`, which is one more thing to
  follow when reading it.

What it buys: a window bug is fixed once. The two fixed on 30 December were each
fixed twice.

## Left out on purpose

- Sharing `test_ui.lua`. Most of it is the same, but changing the tests and the
  window together would leave nothing steady to compare against. It is a good
  next step afterwards.
- Making the page grow with Text Size. That is a change people would see, so it
  should be its own decision.
- The plugin's C++ code.

## Approved

1. **The split:** the shared window, with each app keeping its own preview.
2. **When:** after the open pull requests are merged and tried in REAPER, not on
   top of them.
