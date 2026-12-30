# 0012. Random keeps its order until Shuffle

Taken 2026-12-30. Stands.

## Context

Random was dealt afresh from `math.random` each time the block was made, and
the block is made again whenever any setting changes. An order you liked was
gone as soon as you touched the gate, and could not be had back.

## Decision

The order comes from a number, `st.seed`, saved with the other settings. It
changes only when **Shuffle** is pressed. The button is beside the directions
of an arpeggio and a run, and only while Random is chosen.

- One seed for both panels: one setting shown in two places.
- `E.shuffle` goes on until the notes really change. Three notes have six
  orders, so one press in six would otherwise have looked like nothing happened.
- `newState` has no seed, and without one the engine draws on `math.random` as
  before. Noterator and Miderator run this engine unchanged and seed
  `math.random` themselves to deal new results. A default seed would have
  frozen their Random, silently.

## Alternatives considered

- **Shuffle on pressing Random again**: nothing on screen says it can be done.
- **A Reset to the first order**: there is nothing special about the first one.
- **The seed shown as a number to type**: a programmer's word on a musician's
  window.
