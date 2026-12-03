---------------------------- MODULE Drill ----------------------------
\* One 练习 attempt (Sources/ChessmirrorKit/Drill.swift): the player's move, the engine's
\* answer and the player's cancel arrive in whatever order the device gives them. The drill
\* is @MainActor, so each action below is one main-actor step between two awaits; the engine's
\* search (`engine.weigh`) is the await, and its answer lands as a step of its own.
\*
\* The promises, by their names in truefit.toml:
\* - PracticeLogRecordsAnAttemptOnce: the practice log holds one line for the attempt once it
\*   is settled, and never two.
\* - ADrillReplyWithinTwoPointsPasses: the verdict is of the move on the board, and it passes
\*   exactly when that move cost no more than the 记录线 (two points).
EXTENDS Naturals

CONSTANTS Line,      \* the 记录线: a move costing more is recorded, so fails
          MaxGoes    \* how many moves the player may offer (a cancel and a retry each)

\* Two moves the player may try, one on each side of the line, by what each costs in points of
\* 胜率 as the shared search reads it.
Moves == {"near", "far"}
Cost == [m \in Moves |-> IF m = "near" THEN Line - 1 ELSE Line + 3]

VARIABLES game,      \* "start", or the move on the drill's board
          judging,   \* isJudging
          verdict,   \* "none", "passed" or "failed"
          judged,    \* the move the verdict is of ("none" before one)
          logged,    \* lines this attempt wrote to the practice log
          tasks,     \* the searches in flight: [id, move, cancelled]
          goes       \* moves offered so far (the task ids)

vars == <<game, judging, verdict, judged, logged, tasks, goes>>

Init == /\ game = "start"
        /\ judging = FALSE
        /\ verdict = "none"
        /\ judged = "none"
        /\ logged = 0
        /\ tasks = {}
        /\ goes = 0

\* Drill.take: the guard, the apply, the wait flag, and the search started.
Take(m) == /\ verdict = "none"
           /\ ~judging
           /\ goes < MaxGoes
           /\ game' = m
           /\ judging' = TRUE
           /\ goes' = goes + 1
           /\ tasks' = tasks \cup {[id |-> goes + 1, move |-> m, cancelled |-> FALSE]}
           /\ UNCHANGED <<verdict, judged, logged>>

\* Drill.cancel: the player leaves or takes the move back before the answer. It cancels the
\* search `judging` holds, the latest one.
Cancel == /\ judging
          /\ tasks' = {IF t.id = goes THEN [t EXCEPT !.cancelled = TRUE] ELSE t : t \in tasks}
          /\ judging' = FALSE
          /\ game' = IF verdict = "none" THEN "start" ELSE game
          /\ UNCHANGED <<verdict, judged, logged, goes>>

\* Drill.judge, after `engine.weigh` returns, and Drill.settle: one main-actor step, with no
\* await between the cancellation check and the append.
Settle(t) == /\ t \in tasks
             /\ tasks' = tasks \ {t}
             /\ IF t.cancelled
                THEN UNCHANGED <<game, judging, verdict, judged, logged>>
                ELSE /\ verdict' = IF Cost[t.move] <= Line THEN "passed" ELSE "failed"
                     /\ judged' = t.move
                     /\ logged' = logged + 1
                     /\ judging' = FALSE
                     /\ UNCHANGED game
             /\ UNCHANGED goes

\* The fault: the search comes back with nothing (`weighed` nil). Drill.judge's defer puts the
\* board back and writes nothing.
SearchFails(t) == /\ t \in tasks
                  /\ tasks' = tasks \ {t}
                  /\ IF t.cancelled
                     THEN UNCHANGED <<game, judging>>
                     ELSE /\ judging' = FALSE
                          /\ game' = "start"
                  /\ UNCHANGED <<verdict, judged, logged, goes>>

Next == \/ \E m \in Moves : Take(m)
        \/ Cancel
        \/ \E t \in tasks : Settle(t) \/ SearchFails(t)

Spec == Init /\ [][Next]_vars

TypeOK == /\ game \in Moves \cup {"start"}
          /\ judging \in BOOLEAN
          /\ verdict \in {"none", "passed", "failed"}
          /\ judged \in Moves \cup {"none"}
          /\ logged \in 0..MaxGoes
          /\ goes \in 0..MaxGoes

PracticeLogRecordsAnAttemptOnce ==
    /\ logged <= 1
    /\ (verdict # "none") <=> (logged = 1)

ADrillReplyWithinTwoPointsPasses ==
    verdict # "none" =>
        /\ judged = game
        /\ (verdict = "passed") <=> (Cost[judged] <= Line)
=============================================================================
