# The 把关 switch always moves

The switch used to be pressable only some of the time. It was grey while a move was being weighed
or an exercise had the board, for the whole of a 练习
([ADR 0047](0047-practice-is-played-under-no-slips.md)), and with no engine. Each case was
reasonable on its own. Together they made the one mode switch on the page grey every time a move
went down, and for the rest of any game that began as a 错题:
「不管在什么情况下，把关都可以打开或者关闭」.

**The switch always moves.** It is the player's say on whether their hand is stopped, and there is
no state of the board in which that is not theirs to say.

- **Under a judgement, the move is ruled under the switch as it stands when the weighing ends.**
  Switching off while 把关 is judging lets that move stand, and switching on refuses one that costs
  the 记录线. A move whose refusal has already been ruled is taken back; the switch then holds for
  the next one.
- **In a 练习, the switch writes into the drill.** The session keeps no second copy, so the attempt
  is ruled under what the switch says. A drill still *arrives* under 把关. Switched off, a wrong
  answer is still a wrong answer: the verdict fails, the log records the go and the book counts the
  遭遇; the move is only left on the board.
- **With no engine, the switch is still the game's.** Nothing is measured until an engine is
  attached; from then on 把关 does its job.
- **Under an exercise, the exercise keeps the board.** The switch is about the game's next move.

The two numbers are not the switch. They do not move under a judgement or in a 练习, where the
记录线 is what the attempt passes or fails by.

## Consequences

- A practice file can say 把关 was off. The book reads it the way it reads any other game.
- The switch and the two numbers end in one write of the lines: into the drill while a 练习 is on,
  into the session's own otherwise.
