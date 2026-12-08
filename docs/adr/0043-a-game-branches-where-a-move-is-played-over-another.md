# A game branches where a move is played over another

ADR 0028 made a Game a list: browsing back and playing something else **replaced** what followed,
because taking a move back and playing another is one game, not two.

That held for a game the player was playing. It broke on a game the player was *reading*. Open an
imported game, tap move ten, play the move you would have played, and the thirty moves after it
were gone from the file, with nothing to say so and nothing to bring them back: 「导入的棋谱，我点击某一步并自己走了之后，貌似把原来的棋都覆盖了」.
Trying an idea from the middle of a game is exactly what a reader does with one.

**So a Game is a tree again, with one 树干.** Playing over a move puts the line that was there
beside the new move as a 分支, whole, with everything that was said about its moves, and the record
can switch between the lines where they fork. The tree never loses a line.

**The 树干 is the line the game arrived as**, imported or played out at the board, and it stays the
树干 whichever line is on the board. The record inks a 树枝 in its own colour, so a line the player
tried cannot be mistaken for the game they were reading.

The file says which line is the 树干 only where the default is wrong (`[%trunk]`, `[%branch]`). A
file with no markers reads the way every other program writes one: the mainline is the game and
the brackets are asides.

**把关 lands the same way.** A move weighed from an earlier position (ADR 0035) lands in the 原局
itself, so the line it was played over is kept beside it. The board shows that shape while the
engine thinks, so nothing on the strip disappears and comes back.

**A pending 试招 travels with its line.** It rides on the move that stood at its position when the
line leaves the board, and is pending again when the line comes back (ADR 0037). A refusal at the
very end of a line is lost: there is no move for it to ride on.

## Consequences

- The 错题本, the 错招 list and the Review read the line on the board. A mistake on a 树枝 that is
  not on the board is in the file, and not in the book until the 树枝 is.
- The file is one PGN with brackets, plus two markers nothing else reads.
- A 错题 is a position, not a Ply (ADR 0028), so a 错题 on a 分支 is the same 错题 as on the 树干.
