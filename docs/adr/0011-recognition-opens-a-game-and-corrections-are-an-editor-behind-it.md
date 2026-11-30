# Recognition opens a Game, and corrections are an editor behind it

Recognition goes straight to the Game: the recognised Position opens as a playable board,
and the screen ADR-0008 made mandatory is now the Piece Editor, one tap away, entered only
when something came out wrong. Revises ADR-0008, whose reasoning about what can go wrong
stands; only where the screen sits in the flow changed.

Three things took the gate's job away:

- **The Game screen already answers the knowable unknowables.** Orientation, side to move
  and each colour's Controller are changeable at any point in a Game, so the gate asked the
  same questions one screen early.
- **Shaky Squares survive the trip.** They stay ringed on the played board until the first
  move, and the photograph is one tap away. The recogniser may be wrong, never *quietly*
  wrong: the doubt is shown where the user is looking, not on a screen held in front of them.
- **A mirrored Orientation reads fastest on a board you are about to play**: your own pieces
  sit at the far side.

## Consequences

- A good recognition costs zero taps and a bad one costs one. It is knowingly a risk, a
  player can start moving on a misread board; the mitigations are the ringed squares, the
  thumbnail and how cheap the fix is.
- An illegal reading opens the editor, not the camera: the board was found and one square
  came out wrong, and refusing it as "no board" would throw away sixty-three correct squares.
  The validator still guards the engine, now on the way out of the editor.
- The editor holds only what the Game screen cannot express (pieces on Squares, castling,
  en passant); nothing operable on the Game screen is duplicated there.
- The photograph is compared in place, under the pieces, not beside them: recognition knows
  the board's rect, so the cropped picture lands square on square. Side by side halves either
  the board or the photograph on a phone, and makes the eye find each square twice.
- What is kept of a recognised game's picture is the board, cut out: the crop is the
  alignment, so no rect travels with the image or into the PGN.
- Editing is allowed only before the first move, since a new start would invalidate moves
  played; a position noticed late is fixed by a fresh Recognition.
- Correcting keeps the same Game, so a fixed recognition leaves one library entry, not two.
