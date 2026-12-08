# The engine's opinion has no switch

The engine's opinion was once off at the start of every Game and behind one deliberate press. When
the strip under the board was unified around 把关's judgements, the press went. What stayed behind
was the flag it had thrown, and everything that hung off its other value: an advisory search the
board itself started, a Score in the strip's voice, and the 收下 sentence under the record. Nothing
on the phone could reach any of it, and the screen tests photographed it anyway.

**So the flag is gone, and the app has one answer to "what does the engine say about the position
in front of me": nothing.** The badge says what the move just played cost and where it landed (ADR
0027); the strip says how deep the search has got (ADR 0020); a card says what it was asked (ADR
0023, 0025). None of those is an opinion about the position the player is looking at, and no
switch turns one on.

A flag with one live value is not a mode, it is a constant with a name, and every branch under its
other value is a screen nobody can see.

## Consequences

- The strip is quiet when there is nothing to report, whatever the engine thinks.
- The one search the board starts is the shared bounded search of the position, for 把关 and the
  badge (ADR 0039). A card that asks gets a Stint of the same search, and its answer is kept for
  the card.
- The advantage bar reads the badge's number first, and falls back to whatever Analysis a card has
  asked for. The bar may show the assessment; what is gone is the strip *saying* it.
- **收下 has no surface at present.** `Settlement` stays in the kit, tested, for the day it is
  given one.
