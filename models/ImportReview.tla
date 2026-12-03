------------------------- MODULE ImportReview -------------------------
\* A batch pull and the library's review chain (Sources/ChessmirrorKit/PGNImport.swift,
\* GameLibrary.swift). 入库 and 自动拉局 write a batch while the chain may still be judging an
\* earlier one; the player may edit or delete a game mid-Review; the engine may fail to settle a
\* position; the app may be quit with games waiting. Each action is one main-actor step: the
\* write of a batch (`PGNImport.write`) is synchronous, and the chain's Review is the await.
\*
\* The promise, by its name in truefit.toml:
\* - ABatchPullIsReviewedAtOnce: every file a pull wrote is, from that step on, waiting in the
\*   chain, being judged, reviewed, or ended for a reason of its own (the player changed it, the
\*   engine failed, the app was quit) - never left out of the chain.
EXTENDS Naturals, FiniteSets

CONSTANTS Games,     \* the games the sites may offer
          MaxPulls   \* how many pulls may be pressed (or fetched)

None == <<"none", 0>>  \* no file: a tuple, so TLC can compare it with one

\* A file is the game it holds and the pull that wrote it: `PGNImport.write` names each file fresh
\* (`GameLibrary.newURL`), and the chain is keyed by the file (`reviewing`, by URL), so a game
\* deleted and pulled again is a second file.
Files == Games \X (1..MaxPulls)
GameOf(f) == f[1]

VARIABLES library,   \* the files in the folder
          pulled,    \* every file a pull wrote
          queued,    \* `reviewing` keys whose Review has not started
          judging,   \* the game the chain's Review is on, or None
          changed,   \* files edited or deleted while waiting or under Review
          reviewed,  \* files whose Review landed and was written
          ended,     \* files whose Review ended without one: superseded, failed, or quit
          pulls

vars == <<library, pulled, queued, judging, changed, reviewed, ended, pulls>>

Init == /\ library = {}
        /\ pulled = {}
        /\ queued = {}
        /\ judging = None
        /\ changed = {}
        /\ reviewed = {}
        /\ ended = {}
        /\ pulls = 0

\* PGNImport.write: skip what the library holds, write the rest, and put each written game in
\* the chain (GameLibrary.reviewImported) in the same step.
Pull(batch) == /\ pulls < MaxPulls
               /\ batch # {}
               /\ LET held == {GameOf(f) : f \in library}
                      written == {<<g, pulls + 1>> : g \in batch \ held} IN
                  /\ library' = library \cup written
                  /\ pulled' = pulled \cup written
                  /\ queued' = queued \cup written
               /\ pulls' = pulls + 1
               /\ UNCHANGED <<judging, changed, reviewed, ended>>

\* The chain's next task: the previous one is done, this Review starts (ImportReview.judge).
StartReview == /\ judging = None
               /\ \E g \in queued : /\ judging' = g
                                    /\ queued' = queued \ {g}
               /\ UNCHANGED <<library, pulled, changed, reviewed, ended, pulls>>

\* The Review lands: written when the game is as it was, superseded when it changed.
LandReview == /\ judging # None
              /\ IF judging \in changed
                 THEN /\ ended' = ended \cup {judging}
                      /\ UNCHANGED reviewed
                 ELSE /\ reviewed' = reviewed \cup {judging}
                      /\ UNCHANGED ended
              /\ judging' = None
              /\ UNCHANGED <<library, pulled, queued, changed, pulls>>

\* The faults.
\* The engine cannot settle a position (ImportReview.Failure): nothing is saved.
ReviewFails == /\ judging # None
               /\ ended' = ended \cup {judging}
               /\ judging' = None
               /\ UNCHANGED <<library, pulled, queued, changed, reviewed, pulls>>

\* The player edits a file, or deletes it, while it waits or is judged.
Change(f) == /\ f \in library
             /\ changed' = changed \cup {f}
             /\ \/ library' = library \ {f}
                \/ UNCHANGED library
             /\ UNCHANGED <<pulled, queued, judging, reviewed, ended, pulls>>

\* The app is quit: the chain, held in memory, is gone with what it held.
Quit == /\ ended' = ended \cup queued \cup (IF judging = None THEN {} ELSE {judging})
        /\ queued' = {}
        /\ judging' = None
        /\ UNCHANGED <<library, pulled, changed, reviewed, pulls>>

Next == \/ \E batch \in SUBSET Games : Pull(batch)
        \/ StartReview
        \/ LandReview
        \/ ReviewFails
        \/ \E f \in library : Change(f)
        \/ Quit

Spec == Init /\ [][Next]_vars

TypeOK == /\ library \subseteq Files
          /\ pulled \subseteq Files
          /\ queued \subseteq Files
          /\ judging \in Files \cup {None}
          /\ pulls \in 0..MaxPulls

\* One Review at a time: the chain runs on the one engine.
OneReviewAtATime == judging # None => judging \notin queued

ABatchPullIsReviewedAtOnce ==
    \A f \in pulled :
        \/ f \in queued
        \/ f = judging
        \/ f \in reviewed
        \/ f \in ended
=============================================================================
