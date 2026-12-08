# Advice runs in ten-second Stints, and the strip under the board says so

The Analysis in front of a player was **unbounded** (docs/adr/0009): it deepened for as
long as it was left alone. **The advisory search now runs a ten-second Stint and stops**;
the player can put another one on.

The reason is a phone. A screen left standing on a table turned every core loose on a
position nobody was looking at, felt as heat and paid for in battery. Past about ten
seconds another ply almost never changes which move is recommended, and where it does,
the player is the one who knows, so they are the one who asks.

**The Stint is a clock the session keeps, not a budget handed to the engine.** The pause
gate refuses an unbounded search while the app is away and holds a bounded one, because a
bounded search has somebody waiting on its answer and an unbounded one belongs to a screen
(docs/adr/0009). Advice belongs to a screen however few seconds it runs for; as a bounded
search it would be held for a screen nobody is looking at.

**A search that stops has to account for itself.** A number that quietly stops moving looks
like an engine that has died, so the strip under the board shows the Depth while it climbs,
and offers another Stint when it has stopped.

## Consequences

- The heat is bounded by the moves played, not by how long the app is open.
- Depth is on the screen as one figure and no speed: not "the engine is fast" but "the
  engine has stopped here".
- Every way a search ends goes through one place: a Stint's clock outliving the search it
  was wound for would stop the search that replaced it.
- The engine's own move is untouched: it ends by itself, on the shared position budget
  (docs/adr/0039), and is never prodded for more.
- A Review is untouched. Its point is one uniform Depth across a Game, and a Stint is a
  wall clock.
