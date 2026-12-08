# The opponent plays on the shared position search, and has no clock of its own

ADR 0009 gave the engine's own move a clock, the one dial on the opponent. Then every live search
in the app was made one search: the position in front of the player is searched once, on one
budget, and 细判, the cards, an asked move and the opponent's own move all read that result. At
满力 the engine's move *is* the shared search of the position; at a rung it is a search of its own,
bound to the rung, on the same budget (docs/adr/0038).

That made the clock a dial connected to nothing: still kept, still settable, still restored on
reopening, and read by no search.

**So the clock is gone, and this records that it was a decision rather than an oversight.** The
opponent gets what every live position search gets. What ADR 0009 wanted the clock for is answered
elsewhere:

- *A stronger opponent for somebody who wants one.* That is the 棋力 now (ADR 0038).
- *A reflex is not a thinking time; lunch is not one either.* The shared budget has a floor and a
  ceiling of its own, and neither depends on how long the player took.
- *A move every half-second is a wall of notation.* The engine's move is a full position search,
  which is never that fast, and a move taking too long can be asked for at once.

> Amended in part by
> [ADR 0049](0049-the-opponent-never-replays-a-game-it-has-already-played.md): a finished position
> search *is* that fast, because the store answers it out of a file. The opponent is the one reader
> a stored result may answer only once.

## Consequences

- Nothing offers a clock on screen, and a reopened game has no clock to come back to.
- ADR 0009's mirrored time and named clock are superseded. The rest of it stands: one engine, and
  full strength for every search that is not the opponent's own move.
- 棋力 is the one dial on the opponent. The 记录线 is a dial on the coach, and that is the other
  question.
- `EngineClockTests` holds every live search to `PositionSearches.budget`, which is the test that
  would have caught a clock quietly coming back.
