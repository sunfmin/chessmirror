# A Ply's evaluation belongs to a Review, and to nothing else

A Ply's evaluation once had three writers at different Depths from different engines: the
live search during play, a Review, and a PGN import's lichess `[%eval]`. Nobody had said
which wins.

That stops being survivable once Drills are chosen by ranking the differences between
consecutive evaluations. A "before" from a Depth-10 live search and an "after" from
lichess's Depth-30 cloud eval read as a swing that never happened: mixed provenance
manufactures mistakes and hides real ones. The app may be wrong but never *quietly* wrong.

So the field is a Review's, exclusively, and the invariant is structural:

- **Only a Review writes it.** One engine, one uniform Depth, one pass over the whole Game.
  A Review also keeps the Line it produced, under the same rule.
- **The live search writes nothing into the Game.** It was always provisional (ADR 0009:
  it must never feed a Review's curve); it stays on screen as a snapshot, not a record.
- **An imported `[%eval]` is kept, labelled, and never trusted.** It has its own slot, is
  shown as lichess's number, round-trips out as it came in, and nothing is judged, ranked
  or drilled by it. As ADR 0003 refused a second opinion about the rules, this refuses a
  second opinion about how well somebody played, when the app's own Review is seconds away.
- **A Review's Depth is one tag on the Game, not a field per Ply.** Uniformity is what a
  Review *is*, so "has this been reviewed, and how deeply" becomes a fact the app can act
  on, offering to redo a shallow Review deeper rather than mixing the two.
- **The starting position's Score is saved too**, so the first move's quality can be
  recomputed from the saved file, which is where everything about a Drill is derived from.

## Consequences

- A lichess game that arrives already analysed brings good, deep numbers that are ignored
  until a local Review has run. Accepted: the alternative is a ranking nobody can trust,
  and a Review is cheap.
- Games saved before this, with no Depth tag, are treated as unreviewed: their numbers are
  read for display and never for ranking.
