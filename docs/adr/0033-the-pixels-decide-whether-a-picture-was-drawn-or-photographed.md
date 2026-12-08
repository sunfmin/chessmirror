# The pixels decide whether a picture was drawn or photographed

The main way a position gets into this app is a **screenshot** of a lichess review. Holding
the phone up to a real board is rarer, and photographing a printed diagram rarer still. The
pipeline was built for the rare case first (docs/adr/0007, docs/adr/0013) and gave every
picture the same preparation.

A screenshot is square on, so there is no perspective to correct; it is drawn rather than lit,
so there is no lamp, shadow or shine to normalise away; and its squares are flat single values.
Every stage built for the photograph is, on a screenshot, either wasted time or a way to be
wrong.

**The picture says which it is.** Not the door it came through — the album holds both kinds —
and not a flag, which would be a question the person has to answer about their own screenshot.
`BoardGeometry.checkerScore` already measures exactly what differs, before a single Cell is
judged: how cleanly the board's two square colours separate. Drawn boards score 63 and up;
photographs 23 and down, a printed book diagram, the hardest case, included. The line goes at
40, between them rather than at either edge.

Two consequences follow from one number:

1. **No rectification.** A screenshot returns from the axis-aligned read, without the search
   over quads.
2. **No light to follow.** A photograph's light is read beside each Cell, so that a gradient is
   followed rather than averaged away. A drawn board has one light value, and the whole grid
   gets it.

## Consequences

- Provenance is on the `Recognition`, so a reading can say which preparation it was given, and
  a test can hold it.
- Rule 2 is steadier as well as cheaper. A highlighted square, a move arrow or a check ring can
  pull a local median off, and lichess draws those constantly.
- A screenshot *of* a photograph and a photograph of a screen are both read as photographs. It
  is the pixels that have to be read, not the file's history.
- A drawn board this misjudges pays a slower read, not a worse one: the quad search still has to
  beat the axis-aligned score to be used. That is why the line can sit in a gap rather than be
  tuned.
