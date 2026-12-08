# The opponent never replays a game it has already played

ADR 0039 put the opponent's own move on the shared position search, and said that search is never
fast. That was wrong about its own store: every finished result is kept, on device in a file that
survives relaunch, and a position already searched is answered inside a frame. That is the point
for 细判, the badge and a card. For the opponent it meant that two engines set to play from the
standard position played the first game at its proper pace, and every game after it at the speed
of a disk read, move for move identical, because Stockfish at 满力 is deterministic.

## The store answers one opponent per position, and no more

An entry that has had a move played out of it is **spent**, and a spent entry never stands in for a
second opponent: the search runs again, at the everyday 搜索预算.

Spending it, rather than never reading it, keeps the common case free. 把关 judges the player's move
by searching the position it made, which is the very position the opponent must now move from, and
that search is still the opponent's own. A second ask for a position already played from is a game
being played again. A result restored from disk is spent from the moment it is read back: whatever
game it was searched for is over.

## At 满力 the opponent tosses between moves it cannot tell apart

A deterministic engine asked the same question twice gives the same answer twice, so searching again
would only have replayed the game more slowly. At a rung, Stockfish already picks among its top
lines at random (ADR 0038). At 满力, 掷子 (`Toss`) picks at random among the lines the search scores
within fifteen centipawns of its first, from the mover's side.

Fifteen is below what a player can feel and far below what the app calls a mistake. A mate is never
tossed for.

**The toss moves a piece; it does not move a number.** The search is still the position's shared
answer: 最佳 is still the first line, and 细判 still weighs a move against it.

## Consequences

- Two engines from the same position no longer play the same game, and each move takes the budget
  it is supposed to take. A 把关 game's reply is still one search, the one that judged.
- `PositionSearches` never commits a shallower result over a deeper one, which a re-search of a
  position a 复判 had answered would otherwise have done (ADR 0041).
- Asking for the engine's move at once plays what the toss picked, not the first line.
- `Toss.strongest` never tosses: it is what a test that expects a particular move asks for.
