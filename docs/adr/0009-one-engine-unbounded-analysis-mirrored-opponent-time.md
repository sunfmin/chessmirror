# One engine, unbounded Analysis, Mirrored Time for the opponent

The app asks the engine for three things — advice on the position in front of the player,
the opponent's move, and a Review's uniform scores — and does all three through a single
`Stockfish::Engine` behind a serial Swift actor that stops the previous search before
starting the next. The three never overlap in time anyway.

Advice is asked for **unbounded**: iterative deepening, re-rendered as depth climbs, with
reproducibility given up. ADR 0020 stops it after a ten-second Stint by a clock the session
keeps, so the request itself stays unbounded.

Each colour has a **Controller** — the player's hands or the engine — switchable at any
point in a Game, so hand-moving both sides, playing one, swapping and engine-versus-engine
all fall out of one model. The engine plays at full strength except for the opponent's own
move, which ADR 0038 binds to a 棋力. Mirrored Time, the clock this ADR first gave that
move, is gone: ADR 0039 runs it on the shared position search.

## Consequences

- One resident copy of the network and one transposition table: a second instance would
  double the network and put a phone at risk of being killed.
- During a game the per-move scores are at whatever depth was reached, so they are drawn as
  provisional and never fed into a Review, which needs one uniform Depth (ADR 0016).
- The engine only plays from the **latest** position, so browsing back pauses a
  self-playing game and 回到最新 carries it on, with no stop button.
- Search stops when the app leaves the foreground, and the gate sits in the engine, not
  the screens: a screen can forget, and would leave a phone thinking in a pocket.
- A search wanting to start while the app is away is refused if unbounded, because it
  belongs to a screen that asks again on the way back, and held if bounded, because someone
  waits on its answer. A Review needs the hold: stopped and resumed ply by ply, it would not
  be at one uniform Depth.
