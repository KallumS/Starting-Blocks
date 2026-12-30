# Starting Blocks

> **This is the `plugin` branch: the VST3 and CLAP plugins.** The REAPER version lives on
> `main` and does not include any of this. Changes to the REAPER version are
> made on `main` and merged into `plugin`; `plugin` is never merged into `main`.

A catalogue of the smallest useful pieces of music - chords, arpeggios, runs,
melodic steps, leaps and held notes - that you pick by key, scale and scale
degree and then drop into a REAPER project.

The idea is that a song starts from parts, not from a blank arrange. Pick a
key. Pick a degree of it. Then pull in the block you want and keep going.

| | |
| --- | --- |
| `reascripts/Starting Blocks.lua` | The script you run. Its name and its piano roll. |
| `reascripts/sb_window.lua` | The window: every control, the settings, and getting blocks into the project. |
| `reascripts/sb_engine.lua` | The music: keys, scales, chords, generators. No REAPER in it. |
| `reascripts/sb_midi.lua` | Writing a block out as a standard MIDI file. |
| `reascripts/sb_look.lua` | The themes, and the fades on the buttons. |
| `reascripts/sb_place.lua` | Everything that touches REAPER: inserting, exporting, auditioning. |
| `docs/BLOCKS.md` | Every block it can make. Generated from the engine. |
| `docs/COLOUR.md` | The colour scheme, for reference and for reuse. |

The keys, scales and note spelling are
[ScaleView for REAPER](https://github.com/KallumS/ScaleView-for-Reaper)'s,
unchanged, so the two apps agree on what a scale is and on what to call its
notes. F# major spells its seventh E#, here as there.

## Installing

**With ReaPack** (easiest, and it keeps it up to date): Extensions ->
ReaPack -> Import repositories, paste
`https://raw.githubusercontent.com/KallumS/Starting-Blocks/main/index.xml`,
then Browse packages, find Starting Blocks and Install. You still need ReaImGui (step 1 below).

**By hand:**

**1. Install ReaImGui.** The script will not start without it.

In REAPER: Extensions -> ReaPack -> Browse packages, search for `ReaImGui`,
right-click it and Install. Then Extensions -> ReaPack -> Apply changes, and
restart REAPER.

If you have no ReaPack, get it from [reapack.com](https://reapack.com), put the
file it gives you in `UserPlugins` inside the resource path below, restart, and
then do the above.

**2. Put all six files in one folder under Scripts.**

Options -> Show REAPER resource path in explorer/finder, then into `Scripts/`.
Make a folder and put these six in it together:

```
Scripts/Starting Blocks/
  Starting Blocks.lua
  sb_window.lua
  sb_engine.lua
  sb_midi.lua
  sb_place.lua
  sb_look.lua
```

They have to be in the same folder. `Starting Blocks.lua` needs the other five
beside it, so splitting them up stops it working.

The resource path is `%APPDATA%\REAPER` on Windows,
`~/Library/Application Support/REAPER` on macOS and `~/.config/REAPER` on Linux.

**3. Load it as an action.** Actions -> Show action list -> New action ->
Load ReaScript, and pick `Starting Blocks.lua`. It turns up in the action list,
where you can run it, give it a shortcut, or right-click a toolbar button to
put it there.

It is a toggle, so running the action again closes the window. Escape closes it
too - unless the keyboard's ring is on a control or a menu is open, when the
first Escape only lets go of that.

### If something goes wrong

**It says it needs ReaImGui.** The extension is not installed, or REAPER has
not been restarted since it was.

**It errors on the line that loads ReaImGui.** Your ReaImGui is older than the
version the script asks for. Either update it, or change `dofile(imgui_path)("0.9")`
near the top of `sb_window.lua` to the version you have.

**It cannot find `sb_window.lua`, `sb_engine.lua` or another file.** The six files are
not in the same folder. `sb_window.lua` is new in 2.10, so if you update by hand,
copy all six again.

**Audition makes no sound.** It plays through REAPER's virtual MIDI keyboard,
so it needs a track that is record-armed with input monitoring on, holding an
instrument. Insert, Place and Export do not need any of that.

**You had version 1 installed.** Remove `Starting Blocks.jsfx` from `Effects/`
and `Starting Blocks Bridge.lua` from `Scripts/`. The JSFX is retired and the
bridge now does nothing.

## Using it

**Key** across the top, then **Scale**, then the **Scale Degree** as a Roman
numeral. The numerals are cased and marked for the chord the scale actually
builds on that degree, so the vii of major reads `vii°` and the III of natural
minor reads `III`.

Then pick what kind of block you want - **Chord**, **Arpeggio**, **Run**,
**Melody** - and only that block's options are on screen. The piano roll
underneath is whatever you have currently built.

Arpeggios read the chord you set in the Chord tab, so there is one chord picker
rather than two.

Chords are measured in **bars**, from a quarter of one up to eight - a single
chord stab is a quarter-bar chord. Arpeggios and runs are
measured either the same way or in **repeats**, and you pick which: one repeat
is one pass of whatever the direction produced, so the block comes out as long
as the arpeggio and no longer, while a bar length cycles the pass and cuts it
at the bar line. A melody is however long its own notes make it.

A melody can also **sustain**: one note, held for the rate, which is the
smallest melodic thing there is. It has nothing to point in a direction and no
shape to take, so the panel puts the scale degree where the shape was - the
same degree you chose in step 2, offered again where it is the only thing left
to decide.

A chord can be **chopped** into segments and struck again in each one, from
1/64 up to 1/1.

Every block can be **straight, triplet or dotted**, and starts straight. It is
one setting shown on every panel, and it applies to whatever that panel reads
as a rate: the chord's chop, the step an arpeggio walks in. A block that is not
straight says so in its name.

**Random** deals the notes of an arpeggio or a run in an order of its own. The
order stays as it is while you change anything else, and when you open the
window again; **Shuffle**, beside it, deals another.

MIDI has 128 pitches, 0 to 127. A block that climbs past the top, such as four
octaves with Octave at +3, keeps the notes that fit, and the line under the
preview says how many are left out.

A bar is as long as the project's time signature says at the edit cursor. When
that changes, the block on screen changes with it.

Everything leaves at velocity 100. Shaping a block's dynamics is a job for the
MIDI editor once it is in the project, not for a slider on every panel here.

## Getting a block out

- **Insert at Cursor** puts it on the selected track at the edit cursor, as one
  MIDI item named after the block.
- **Export MIDI File** writes it into `<REAPER resource path>/Starting Blocks/`.
  Point the Media Explorer at that folder and every block you export is one
  drag away from the arrange.
- **Audition** plays it through the virtual keyboard, so a record-armed and
  monitored track sounds it. A deferred script wakes about thirty times a
  second, so this is a preview rather than a performance - a note lands on the
  nearest wake-up, not on the sample. Anything that needs to be exact wants the
  block in the project, where REAPER plays it properly.

## As a VST3 or CLAP plugin (Mac)

Starting Blocks also comes as a VST3 and a CLAP plugin for any DAW on a Mac (Apple
Silicon and Intel). The window is the same one, run from the same script, so
it picks blocks the same way; what changes is how a block gets out, because a
plugin cannot put an item on a track:

- **Play with the Song** plays the block over and over while the song plays,
  lined up with its bars, out of the plugin's MIDI output. Put the plugin in
  front of an instrument (in REAPER, above it in the FX chain; in Bitwig, as a
  note effect).
- **Drag into Song**: drag the button onto a track and the block lands there
  as a MIDI clip.
- **Audition** plays it once, or looped, at the song's tempo, timed to the
  sample.
- **Export MIDI File** saves it in `Music/Starting Blocks` and shows it in Finder.

Each copy of the plugin remembers its own block with the project.

To install: download `Starting-Blocks-macOS.zip` from the repository's **Releases**
(or, for the latest build, **Actions → Plugins → the newest run →
Artifacts**), unzip it and follow `INSTALL.txt` (two folders to copy into,
and one Terminal line, because the plugins are not signed with an Apple
developer certificate).

## Bigger text, and the keyboard

The window follows Apple's design guidelines for Mac apps
([what that covers](docs/apple-hig-review.md)).

- **View → Text Size** makes everything bigger, up to twice the size: 100%,
  125%, 150% or 200%. **Cmd+=** and **Cmd+-** (Ctrl on Windows) do the same,
  and **Cmd+0** goes back to 100%. It remembers your choice.
- **View → Theme**: the window in any of Kalibre's twenty colour themes:
  Midnight Yellow (as it always was), Violet Lime, Crimson Night, Obsidian,
  Silver Lagoon, Cobalt Flare, Emerald Glow, Ember Gold, Frostbite, Copper
  Tide, Plum Gold, Pebble Lemon, Graphite Tangerine, Gunmetal Blue, Slate
  Mint, Ink Azure, Chalk Apricot, Concrete Green, Steel Turquoise and Linen
  Meadow. Silver Lagoon, Pebble Lemon, Chalk Apricot, Concrete Green and Linen
  Meadow are the light ones.
- A button's colours pass from one to the other when it's chosen or pointed
  at, instead of jumping. **Fades** in the same menu turns them off.
- **The keyboard alone works.** Press **Tab** or an arrow key and a white
  ring appears round a control; Tab and the arrows move it, and **Space** or
  **Return** clicks. **Esc** lets go of the ring (or closes the menu) first;
  with nothing in hand, it closes the window.
- **Rows wrap** at the window's edge at any text size, so nothing is cut off,
  and the window can't be made so small that a control is out of reach.
- **Tooltips** say what each slider and the Loop box do, and appear for the
  control the keyboard is on as well as the one under the pointer.
- **The window's title names the block** you are looking at.
- **Messages appear at the top** and stay until you click **Dismiss**.
- A chosen button is yellow, or its theme's own bright colour.

## Checking it

```
tools/test.sh
```

| | |
| --- | --- |
| `tests/test_engine.lua` | The generators, by running them. Every direction, repeats, the spelling, the whole catalogue. |
| `tests/test_midi.lua` | The MIDI writer, read back by a parser that is not itself. |
| `tests/test_place.lua` | Inserting, exporting and auditioning, against a mocked REAPER. |
| `tests/test_ui.lua` | Runs the real script headlessly against a mocked ReaImGui, clicking every control in every panel. |
| `tests/test_look.lua` | The themes and the fades: every theme's colours, and how far they are apart. |

This is the part that changed most when the plugin became a script. As a JSFX
the engine was EEL2, which only runs inside REAPER, so what a converging
arpeggio actually came out as could only be checked by reading it. In Lua it
can be asked. `tests/test_engine.lua` is that question, several hundred times.

`tests/test_ui.lua` cannot tell you the window looks right. It can tell you
that every panel draws, that no call reaches a ReaImGui function that does not
exist, that every push is matched by its pop, that clicking any control leaves
the state somewhere the engine can still generate from, and that settings saved
by a version that knew different tables do not index off the end of these ones.

## Notes on the catalogue

`docs/BLOCKS.md` has the whole thing. Two things worth saying here:

The 78 chords follow
[Wikipedia's list of chords](https://en.wikipedia.org/wiki/List_of_chords),
checked against that page's pitch-class column. Two of its entries are not
here: the **Magic chord**'s cell runs two voicings together with no separator,
and the **Northern lights chord** is eleven notes over three octaves. Two named
chords are voiced rather than reduced - the list gives the **Tristan chord** as
the pitch-class set `0 3 6 10`, which makes it a half-diminished seventh and
indistinguishable from one; here it is `0 6 10 15`, F-B-D#-G# as it stands in
the prelude.

Most of what looks missing from that page is not a chord shape at all. Tonic,
Supertonic, Mediant, Subdominant, Dominant, Submediant, Subtonic, the parallels
and counter-parallels, Secondary dominant, Leading-tone triad - all of those
are one of three or four triads under a name that says **which degree of the
key it is built on**. That is the other axis of this script, not a row in its
chord table.

## It used to be a JSFX

Version 1 was a JSFX plus a companion ReaScript. It had to be: JSFX cannot
write a file, cannot reach the REAPER API and cannot start a drag, so the
plugin built blocks and a bridge script put them in the project, the two of
them talking over shared memory.

None of that is needed here. A script has the API, so there is no bridge and no
protocol to keep in step. And the engine is ordinary Lua, so it can be tested.

The JSFX is in the history if you want it: `git log -- 'jsfx/Starting Blocks.jsfx'`.
