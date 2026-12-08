# A game says where the player went wrong in it, and takes them there

A game played last week has a dozen wrong moves in it, and every one is already in the file.
What the game could not do was **say where they are**: on the record a move that cost twenty
points looked exactly like one that cost nothing, and finding the ones worth practising again
meant scrolling and remembering.

So a game lists its own **错题**: one entry per position, oldest first, each with the board that
was on the screen when the player got it wrong.

**A position, not a move.** A position takes N wrong moves: three 试招 and then a fourth move, or
the same 试招 twice. Named after one of them, an entry is half the time named after a move that
was never played. An entry is described **by its picture**, with the move number that tells two
positions of one game apart, the cost, and how many wrong moves were tried there.

- **The record strip marks them**, on the position the move was played from. The mark is an
  overlay, so a card with a mistake in it is exactly as tall as one without.
- **A row under the strip lists them**, and pressing one takes the board to its position.
- **The position is the one before the move.** An encounter in the 错题本 opens after the move,
  with the blunder on the board; a 错招 here is to be tried again, so it lands where the move has
  to be found.

**Two weights, because the app has two lines** (ADR 0027): written down is the 记录线, owed is the
入列线. One list with two weights rather than two lists, because it is one way through one game.

**No Review required, which is where this parts company with the 错题本.** The book compares a
move's cost with the cost of moves in other games, so every score in it has to come from one
uniform pass (ADR 0016), and a move that stood enters it only from a Review. A game's own list
compares nothing across games.

## Consequences

- 错招 is not 错题. A 错题 is a position, shared by every game that reached it; a 错招 is one move
  in one game. The two meet at the position.
- The book and the game's list are two readings of the same Plies. They share the walk
  (`Game.stops(by:)`), and each keeps its own gate over it.
- **The picture is the button.** A small board takes no taps of its own, or pressing the position
  would be dead while pressing the figures beside it worked.
- Walking to a 错题 shows its 试招; a position where nothing was refused has none.
- A game nobody got anything wrong in shows no row at all.
