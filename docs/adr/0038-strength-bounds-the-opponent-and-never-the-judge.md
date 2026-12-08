# 棋力 bounds the opponent, and never the judge

ADR 0009 had no difficulty setting, only a clock. That stops holding the moment the app keeps a
number about a game, such as 连正: the same clock is a stronger engine on a newer phone and a
weaker one on a hot one. A rung the player measures themself against has to be the same rung
tomorrow, and only a bound the engine itself enforces gives that.

So a game has a **棋力**: an Elo from a fixed ladder (`Strength`), up to 满力, which is unbound,
set with Stockfish's own `UCI_LimitStrength` and `UCI_Elo`. Elo rather than depth, because Elo is
the number players already talk in, and a strength-limited engine errs the way a weaker human
does, where a depth-limited one is sharp tactically and blind to the long game. The first game is
at the bottom rung: 满力 was a wall a newcomer met before they had picked anything.

**The bound is on the opponent's own moves and nothing else.** 细判 weighs every move at full
strength at every 棋力, and so do the cards and the 战术发现器: a 掉幅 has to mean the same thing
in every game or the 错题本 cannot add games up (ADR 0016, 0027). With one engine (ADR 0009) that
means the limit is set for the opponent's move searches and cleared for every other search.

**Every engine move records the Elo it was made at**, as an annotation on that move. A 棋力 can
change mid-game, so a game is a sequence of stretches, and the 连正榜 credits each stretch to the
rung it was played at; a stretch against a human is credited to no rung.

## Considered options

- **Named profiles bundling Elo and the lines.** Rejected: a level is one number, and a renamed
  profile would orphan the games played under it.
- **One 棋力 per game, fixed at the engine's first move.** Rejected: a player who lowers the rung
  when stuck has still played the first thirty moves at the higher one.
- **Judging at the level too**, so a beginner is refused less often. Rejected: that is what the
  记录线 is for.

## Consequences

- The last 棋力 picked is remembered, as the rung to offer next.
- Options are set on the serial actor between searches, never during one. A rung changed while the
  engine is thinking restarts that move's search.
- Tests cannot assert which move a bounded engine plays: `UCI_Elo` picks with a seeded random.
  They assert that the bound was set for the opponent's search and cleared for the next.
- 连正 and the 连正榜 are readings of the games and are never stored on their own. Moves played
  with 把关 off, drill attempts and 惩罚 exercises are not counted.
