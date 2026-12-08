# A 试招 keeps the 应招 it earned, and shows it only when pressed

> Amended by [ADR 0041](0041-a-tried-move-can-be-judged-again-deeper.md): a 试招 *can* be
> searched again, deeper, when the player asks for a 复判, and its 应招 is rewritten along with
> its 掉幅.

把关 refuses a move and says nothing about what to play instead: the roll-back *is* the lesson
([ADR 0031](0031-the-player-no-longer-declares-a-reason.md)). But it left the player with no way
to ask the one question a refused move raises: **what was wrong with it?** A player who cannot
see the answer has learnt to avoid one move, not to read a position.

So each 试招 keeps the Line the search that judged it already produced: the opponent's strongest
answer and the few moves after it, in SAN, inside the same `[%tried]` token. Pressing the chip
shows it, as numbered chips and the same numbered arrows on the board.

**Kept rather than looked up, because there is nothing left to look up.** The position a 试招 made
is off the board the moment it is refused, and the Line came back with the Score that refused it.
A second search would re-derive an answer the app had in hand and threw away.

**Asked for rather than shown, because the whole point of the refusal is that it says nothing.**
The reply is not a recommendation and the app must not treat it as one: it is what the move cost,
made concrete, and it appears when and only when somebody presses the chip.

**A reply is drawn in two colours, and they are not "you" and "the engine."** Step one is the move
that was wrong and every step after it answers it, counted from whoever played the 试招: a game
between two people has no engine to colour the second side.

**The Line is cut to what a board can carry** before its arrows are a scribble, the same limit a
mate's arrows have.

It sits inside `[%tried]` rather than in a tag of its own, because a reply belongs to one refused
move: a second token indexed back to its move is a pairing that can drift.

## Consequences

- A 试招 from a file that kept no reply asks the shared position search. Nothing is written back:
  browsing is not a reason to rewrite a file.
- A drill's refusal keeps its reply the same way.
- A reply is annotation. Nothing derives from it, and the 错题 book does not read it.
- The chips are shut while a 惩罚 exercise is open: the answer the exercise is asking for must not
  be one press away.
