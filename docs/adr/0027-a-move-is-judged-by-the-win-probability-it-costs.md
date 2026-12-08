# A move is judged by the win probability it costs, and separate lines are drawn on that one scale

A move used to be named by the centipawns it lost, and the moves worth asking about were the
worst three of each Game by rank. Both are retired.

**A move is judged by the win probability it gives away**, converted from the Score with the
curve lichess judges by, `胜率 = 100 × sigmoid(0.00368208 × 厘兵)`. Centipawns are still what
the engine returns and what a PGN carries; nothing is compared against them.

A centipawn is worth a different amount in every position. Three pawns thrown away from a
winning position barely change who wins, and 100 centipawns from a level one can change
everything; a fixed band has that backwards. The curve is steepest where the game is closest.
Near equality 10% is about 109 centipawns, so the familiar bands survive where they were
right and stop firing where they were not.

Rank went because the questions now pile into a book that outlives the game: **rank guarantees
that a game played well yields exactly as many mistakes as a game that collapsed.** A threshold
says how the player is actually doing, and the player sets it.

**Two lines are drawn on the one scale, because they buy different things.** The 记录线 is what
gets written down, and what 把关 stops the player for
([ADR 0046](0046-no-slips-stops-the-player-at-the-record-line.md)). The 入列线 is what earns a
place in future practice time, never below the 记录线: a mistake can be worth remembering
without being worth drilling. Both ship at ten.

## Consequences

- **The engine's strength is never 把关's difficulty dial.** How strong the opponent is, and how
  much slack the coach cuts you, are two questions; one control for both makes it impossible
  to say who improved.
- `MoveQuality`'s names stay, rebanded onto 掉幅. Naming a move is a separate job from deciding
  what to ask about.
- The advantage bar reads in 胜率, so the bar and the judgement are the same quantity. The
  number beside it stays White-relative
  ([ADR 0026](0026-the-advantage-bar-turns-with-the-board.md)).
- Every evaluation feeding a comparison must come from one depth
  ([ADR 0016](0016-a-plys-evaluation-belongs-to-a-review-and-to-nothing-else.md)). A threshold
  is more exposed to mixed provenance than a rank was, not less.
