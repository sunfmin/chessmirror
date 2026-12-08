# 练习 is played under 把关, and a failure there is an occasion like any other

A drill could always take a wrong answer back, and the app never once did: the drill was handed the
player's two numbers with 把关 off, because the switch belongs to a game and not to a setting
([ADR 0046](0046-no-slips-stops-the-player-at-the-record-line.md)). So a 日课 answer that gave away
twelve points stood on the board, the engine replied, and the player carried on from the worse
position they had just been told about: 「下着下着就从错题里下出一盘新棋」.

**练习 is played under 把关.** It is what a drill *is*: the question is this position, and a wrong
move standing on the board is the question being answered by moving on. The switch is forced on
where the drill is made, so every door into one gets the same game.

> Amended by [ADR 0048](0048-the-no-slips-switch-always-moves.md): a drill still arrives under
> 把关, but the player's switch can take it out, and a wrong answer is then judged and left
> standing.

**A refusal is written down even when nothing else is.** Being stopped and stopping is the
commonest 错题 there is ([ADR 0037](0037-a-refusal-nothing-absorbed-is-written-where-it-happened.md)),
and in practice it is the whole question, so a game carrying a pending 试招 is saved, moves or no
moves.

**A failure in practice is a 遭遇 like any other.** The 试招 goes into the 错题本 through the door
every other 试招 uses, so the position's 复发 counts it. A practice-only kind of 试招 the book skips
was refused: it would have needed a second place where a mistake is true
([ADR 0029](0029-the-practice-log-records-what-happened-never-what-is-due.md)).

The practice log still records the attempt exactly once, and FSRS schedules off the log alone. The
two accounts do not feed each other: the book counts occasions, the log counts goes.

## Consequences

- The 记录线 and 入列线 a drill is given are taken as they are, and the line that judges the attempt
  is the line that refuses it.
- After a wrong answer the position can be tried again by playing on, not by re-answering: the
  attempt is settled.
- Practice keeps its cards. Whether 杀招 and 战术 may be looked at is a different question from what
  stops a move, and opening a card is counted as help rather than refused.
- Every answered 错题 leaves a file in the library: a move and the engine's reply for a pass, a bare
  position and a 试招 for a failure.
