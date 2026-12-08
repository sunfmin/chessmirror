# The engine is Stockfish 19

The vendored engine is the `sf_19` release, in place of `sf_18`. A profile of sf_18 put 40% of a
search thread's time in its accumulator updates, and none of the Makefile's build flags made it
measurably faster. sf_19 changes exactly that part, with one network in place of two, and its
release notes measure it up to +44 Elo.

`Sources/CStockfish/stockfish/` is vendored as VENDORED.txt says, verbatim.

## Stockfish names its network and itself

The network's file name and the engine's name are read from the vendored source
(`EngineService.netFileName`, `EngineService.name`), so the next upgrade changes the file and nothing
that looks for it. A game saved under sf_18 keeps the 「Stockfish 18」 it was saved with, and is still
read as the engine's. `Strength.eloRange` is read from the vendored source too, so the ladder cannot
offer a rung the engine would silently ignore.

## sf_19 validates, by ending the process

sf_19 validates FENs, positions and UCI commands and, through its UCI loop, answers a refusal with
`exit(1)`. The engine is in the app's own process, so one refused input through that loop would close
the app. Two things keep it from happening:

- The bridge never goes through the UCI loop (0002). `Engine::set_position` and `Position::set`
  *return* a `PositionSetError`; the bridge checks every one of them, and a refusal means no
  search and a failed Rules Query, never a half-set position.
- Nothing sf_19 would refuse is handed to it. The validator asks every rule sf_19's
  `Position::set` has, before Stockfish sees the FEN, and names it in the terms the Confirm
  Position screen already explains. The bridge hands it every FEN with one space per field, because
  sf_19 reads a second space as a refused en passant square.

The tests hold one FEN per refusal sf_19 can give to being refused by sf_19 *and* by the validator
first, and hand each to a live engine of both builds.

## Runtime CPU dispatch stays ours

sf_19's `ARCH=arm64-universal` is the same design as 0052. It cannot replace the two targets here: it
renames the builds apart with a pipeline SwiftPM and Xcode do not run, and its CPU query has no Darwin
branch. On Darwin its Makefile builds arm64 as dotprod alone, the A12 crash 0052 exists to avoid.

## What it buys

Measured on the development Mac on 2026-11-22 with `scripts/engine-speed.sh -r 5`, the start position
to depth 25 on one thread, median time: dotprod 2854 ms with sf_18 and 1918 ms with sf_19, armv8
2895 ms and 2213 ms. sf_19 is slower per node and needs 46% fewer nodes for the depth. Two versions
search different trees, so time to depth is compared and not nodes per second.
