# A 试招 can be judged again, deeper, and the game file takes the deeper number

A 试招's 掉幅 comes from two bounded searches, the position it was played from and the position it
made (ADR 0039). On a phone the two ends often stop at different depths, and a tactical position
can stop well short, so the number on the chip is sometimes one nobody should trust. ADR 0034 said
nothing runs again once a move is judged; this reopens that for one act.

**The player can ask for a 复判 of one 试招 from its chip: both ends are searched to the same deeper
level, and the move's 掉幅, 应招 and depth are rewritten in place, in the game file.** The refusal
itself is never rewritten: the move was taken back, and that stays written where it happened
([ADR 0037](0037-a-refusal-nothing-absorbed-is-written-where-it-happened.md)). Only the number changes.

The deeper level is relative to the player's 搜索预算 (`PositionSearches.deeper`).

Three things follow that a reader of the code will otherwise find surprising:

- **A 试招 carries its depth.** One read from an older file has none, and none is shown for it:
  writing the usual depth there would be a guess dressed as a fact.
- **The shared position store keeps the deepest finished result.** A 复判's analysis replaces the
  everyday one for that position, and every later reader gets the deeper answer without searching.
- **The move that stood in the same position keeps its own judgement.** The deeper search may imply
  a different cost for it, and that number is left as it was: each 掉幅 is true at the depth written
  beside it, and re-judging stood moves is a separate act.

## Consequences

- The 错题本 is a cache under file dates (ADR 0029), so a rewritten game is walked again on its own;
  a 遭遇 whose deeper 掉幅 falls under the 记录线 leaves the book by the filter that already exists.
- A 复判 that hits its time cap writes the depth both ends actually reached, the shallower of the
  two, and can be asked for again: the second press continues, it does not restart.
- The 复判 yields to the game: cancelled, with nothing written, if the player moves or leaves the
  screen. What the two ends reached stays in the shared store.
- 应招 is replaced together with the number: a deeper number over a shallower line would split what
  came out of one search.
