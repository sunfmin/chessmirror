# The deck's room is part of the board's budget, and a phone is held in portrait

The deck under the board was sized out of whatever the board left, and the board had a
minimum height of its own. On a short screen the board kept its minimum and the deck paid:
it went invisible, with every action that lives on a card, and nothing on screen said so.
No test could either, because the assertions are words and a hidden view still has words.

## The deck is a child of the column

**The deck takes its room as a child of the column, never from a measurement.** It used to
be an overlay over a spacer measured for how much was left. A layout that settles in one
pass never reports that measurement, and the deck's answer to "not reported yet" was to
hide. A child that takes the leftover pushes nothing around and has no such state.

The board has since gone full width at every size and every text size, so the height budget
this ADR first drew up is gone. The deck is the one flexible child under the board.

## The phone is held in portrait

An iPhone on its side is 402pt tall: no room for a board, two bars, a record and the cards.
The choice was a second layout for landscape or no deck, and the deck is where everything
happens. The iPad keeps all four ways up (docs/adr/0050), so the restriction is stated per
device family, and a test reads it from the built plist.

## Opening a card is the asking

A finding is dealt shut, and the finder goes to work because somebody opened its card, at
whatever position is on screen. No separate switch has to be found first.

## What a card does with its own room

- **The fade shows only while the card holds more than it shows.** A fade on a card that
  fits promises a paragraph that is not there.
- **Numbers grow with the reader's text size, up to a cap.** Beside larger prose, a fixed
  number stops being the important half of its line.
- **Status rows stop growing at the first accessibility size; a card's sentences do not.**
  The sentences are the only text on this screen anybody has to read, and labels grown
  without limit left the card one line tall.

## Consequences

- A phone will not rotate.
- `DeckFloor` reads the card's room off the rendered picture: words cannot witness a
  clipped name or a hidden deck.
- A sparse card still wears empty panel, and a full one cuts a row where the viewport ends:
  the price of a board that does not move when the cards change.
