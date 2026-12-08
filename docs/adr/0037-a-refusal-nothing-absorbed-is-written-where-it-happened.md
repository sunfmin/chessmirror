# A 试招 that nothing absorbed is written down where it happened

A refused move lives in the file as a comment on the move that finally stands, because it
happened at this position *before* that move was found (ADR 0027, 0028). That leaves the case
where no such move is ever played: a player is refused, looks at it, and leaves. Nothing stood,
so nothing was written.

**Nothing happened to the game, and something happened to the player.** They got a position wrong,
and opening the game again showed no trace of it, which is the one thing 把关 exists to prevent.
It is also the commonest way a session ends. So the refusals at that position are written down
too:

```
1. Nc3 {[%tried Qd2 -23%]} *                 ← the refusals before Nc3 was found
1. e4 e5 2. Nf3 {[%pending 2 Qh4 -31%]} *    ← the refusals at the position two Plies in
```

**A `%pending` token carries the position it belongs to**, as how many Plies had been played
there: the player is free to play from anywhere in the game, not only from the end of it.

**`%pending` and not a trailing `%tried`, because the slot is taken.** A comment after a move
already means "refused at the position *before* it", and a comment written past the last move is
the same text in the same place. Every older file would have been re-read one Ply out.

**Before the result token**, because a reader stops at the result. The body is a `%tried`'s: the
move, what it cost, and the 应招 it earned.

When a move is played at that position it takes the refusals with it, as its `%tried` comment.

## Consequences

- A refusal changes the Game without touching a move, so nothing about 错题 may be cached on the
  moves alone.
- Leaving a game right after a refusal writes the file, and a game with no moves can have a 错招.
- A pending refusal is filed under the Ply a move played there would take. When a move absorbs it
  the Ply is the same, so its stop on the record does not move and its 遭遇 in the 错题本 does not
  turn into a second one.
- **The 错题本 reads pending refusals too.** Derived only from the moves, it did not know about the
  one position the player was actually stopped at.
- A 遭遇 that is a refusal opens the game at the position it was played *from*: the move was taken
  back, so there is no position after it to show.
