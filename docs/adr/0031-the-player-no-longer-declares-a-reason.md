# The player no longer declares a reason, and the app still speaks in the seven verbs

The seven verbs — 吃 换 攻 护 躲 挡 占, and 说不清 — ran in two directions. The player picked
one and named a square, and the app held the claim against the board; and `IntentReading` ran
the same vocabulary backwards, stating the engine's move in the player's own words. **The
first direction is removed. The second stays.**

This decision was made *against* the evidence. Retrieval practice transfers by **response
congruency**, whether the answer practised is the answer needed later (Pan & Rickard 2018, 192
effect sizes): d ≈ 0.58 with it, about zero without it once corrected for publication bias.
Elaboration, making the learner say *why*, adds about +0.22, and asking for a reason was that
elaboration, already built and judged automatically.

It was removed for throughput. A drill answered with one move takes ten to twenty seconds, and
one that also asks for a verb and a square twenty-five; a book fed by real games cannot be
worked through at half speed. **The cost is accepted with its consequence stated: the app
drills the same position again, and does not serve the same motif in a new position.** New
positions on a shared theme are the low-congruency case, worth about nothing without
elaboration, so that feature is ruled out until the reason is asked for again.

**What is not negotiable is feedback.** Rowland 2014 finds no testing effect *at all* without
corrective feedback. Every drill says whether the move held; one that failed says what it cost
and what the better move was doing. A move that held is not argued with. `IntentReading` makes
it a sentence — 「Qxd5 吃 d5 上没人守的车」 — rather than a line of notation, which to a 1200
is a second puzzle and not an answer.

## Consequences

- What a move cost is written where the move is, not in the practice log: a 试招 rides in the
  PGN comment on the move that was finally played. That keeps the book derivable from the
  games ([ADR 0029](0029-the-practice-log-records-what-happened-never-what-is-due.md)).
- 战术's sentence is `IntentReading` output too. Deleting the second direction would leave the
  app able to judge a move and unable to say anything about it.
- If throughput turns out to be survivable, asking for a reason is the first thing to put
  back, and it is what unlocks motif drills.
