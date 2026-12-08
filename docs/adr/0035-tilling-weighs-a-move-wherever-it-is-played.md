# 把关 weighs a move wherever it is played

把关 (then 耕棋) measured a hand move only when the eye was on the last Ply of the game. Playing
a move from an earlier position is how this app takes a move back, and a coach that argued with
somebody rewinding a game would be stopping them doing the one thing it exists to let them do.

**But a saved game reopens at its *first* position**, because opening a game is reading it, so the
one move a person is most likely to play was the one move 把关 never looked at. A player reopened
a 错题 they had already passed, with the switch reading 开, and played a losing move from the
opening position: it stood, unweighed, over the move that had passed. The app had silently done
the thing 把关 exists to prevent.

**So the interception follows the move, not the head of the game.** The move is judged from the
position on the board, and the game it interrupts is kept whole while that happens:

- A move that **passes** lands from that position, and the line it was played over is kept beside
  it ([ADR 0043](0043-a-game-branches-where-a-move-is-played-over-another.md)).
- A move that is **refused** leaves the game *and* the cursor exactly as they were. Putting back
  only the position it was played from would swallow the line the player was reading.

## Consequences

- Playing a move while the eye is on an earlier Ply costs a search before it lands. That is the
  trade the mode asks for: 把关 on means every move is weighed, and a mode that weighs *most* moves
  is a mode nobody can trust.
- A move lands unweighed only when nobody can weigh it: the position is over, or there is no
  engine.
- A saved game still opens at its first position, and it is now safe to play from.
