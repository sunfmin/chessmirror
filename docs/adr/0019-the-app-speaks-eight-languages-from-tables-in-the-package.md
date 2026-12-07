# The app speaks eight languages, from tables in the package

Chinese, English, French, Japanese, Korean, German, Spanish, Portuguese. Chinese is the
language the app was written in and the one every other falls back to, key by key: a
sentence not yet translated comes out in Chinese rather than as a key, and a screen is
never half in symbols.

## The words live with the domain, not with the screens

The tables sit in `ChessmirrorKit`, not in the app target, because most of what is
translated is the domain's own vocabulary (漏着, 说不清, "王旁边有王"), not screen
furniture. A domain value that could not name itself in the reader's language would push
that job onto every screen that shows one, and the kit's tests could not assert it. The
app target keeps only what iOS reads before the app runs.

## A `.strings` folder, not a String Catalog

`swift build` copies a String Catalog into the bundle without compiling it: tried, and a
lookup came back as its own key. A package tested under `swift test` and built into an
app needs a form both toolchains read, and that is still `.lproj` folders of `.strings`.

## The language is ours, not the system's

Lookup goes through our own bundle choice rather than `String(localized:)`, because:

- **The person can choose.** A phone in English held by somebody who reads chess in
  Chinese is the ordinary case here. Settings offers 跟随系统 plus the eight, and the
  choice travels with every other setting.
- **Tests can scope one**, so suites side by side do not take the language from each
  other, and a Chinese sentence passes on an English simulator.
- **The fallback is ours.** An empty or missing key falls through to Chinese in our code,
  where a test can see it.

## Two plural forms, not `.stringsdict`

One extra key for the singular. For exactly these eight the rule is small enough to write
down and read. A ninth language with a real plural system (Russian, Polish, Arabic) is
the trigger to switch.

## Drift is a test failure

Every table must hold the same keys, none blank, with the placeholders of the Chinese
they translate: a format that reads past its arguments crashes in the one language
nobody on the project speaks.

## Consequences

- A new sentence is eight edits, and the test says so before a screen does.
- **Not everything on screen is translated, on purpose.** Anything that round-trips
  through a file is a token, not a word: the manual player's name is written into a PGN
  tag and compared on reading back (ADR 0010), so translating it would make a game saved
  on an English phone unreadable on a Chinese one.
- The layouts have to give: a row of one-character Chinese verbs wraps in French rather
  than squeezing words down to "Att…".
