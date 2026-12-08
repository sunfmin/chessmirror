# 把关 stops the player at the 记录线, and has no line of its own

There used to be a third line on the win-probability scale
([ADR 0027](0027-a-move-is-judged-by-the-win-probability-it-costs.md)): the 拦截线, what 把关
stopped the player for, apart from the 记录线, what got written down. **把关 stops the player at
the 记录线.** There are two numbers now, both the player's, both shipping at ten, and 把关 is a
switch that reads the first of them.

The two lines were never two questions. "How much may I give away before I am stopped" and "how
much before it is written down" are both *what counts as a mistake*, and a player who answers them
differently gets a game that contradicts itself: 把关 turned back moves the book would not have
called a mistake, and the player was left to reconcile two dials: 「把把关和错题本的百分比合成一个吧」.
A move 把关 refuses is exactly a move that would have been written down.

The 入列线 still moves on its own and never sits below the 记录线, because "worth remembering" and
"worth drilling" really are two questions. The 记录线 is the only dial 把关 has: the engine's 棋力
never shapes what a move costs
([ADR 0038](0038-strength-bounds-the-opponent-and-never-the-judge.md)).

## Consequences

- **On the game screen 把关 is on or off.** Where it stops the player is changed where the 记录线
  is, in settings.
- The line 把关 stops at is derived and cannot be set, so a game stopping the player somewhere the
  book does not write down is not a state the kit can be in.
- **Nothing already written is rewritten.** A judgement keeps the line it stood under, and the
  连正榜 reads it as it always did. The `Intercept` tag is still written: it is how a file says
  把关 was on.
- **A reopened game takes the switch from the file and the line from the player.** Every way into
  a session — new, reopened, photographed, corrected — is handed the player's lines for this
  reason.
- A player who had moved the 记录线 off ten keeps where they put it, and 把关 follows it there.
