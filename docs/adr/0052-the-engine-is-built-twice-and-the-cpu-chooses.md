# The engine is built twice, and the CPU chooses

The dotprod instructions make Stockfish faster, and an A12 does not have them. iPadOS 26 still runs
on A12 iPads, where the first NNUE evaluation of a dotprod build is an illegal instruction: the app
dies the moment the engine looks at a board. No App Store device requirement can exclude an A12, so
the one build used to be `ARCH=armv8`, and every device paid for it. But the choice can be made on
the device, at run time.

## Two builds of one engine, linked side by side

`CStockfish` builds the vendored tree with the armv8 set. `CStockfishDotprod` builds the same files,
through symlinks, with what `ARCH=apple-silicon` adds. Its define `Stockfish=StockfishDotprod` moves
the whole second copy into a namespace of its own, so the two do not collide and the vendored tree
stays verbatim.

Only the engine is worth the second copy. The bridge's rules queries run on the armv8 build wherever
they run; a dot product is no help to them.

## The CPU chooses, once

`EngineService` asks the kernel (`hw.optional.arm.FEAT_DotProd`) when it starts the engine, and
starts the armv8 build wherever the answer is not yes: armv8 runs on anything. The device's name is
never consulted. A list of models goes stale; the CPU's own answer cannot.

The two builds walk the same tree, which a test holds: dotprod changes how the NNUE layers multiply,
not what they answer.

Stockfish's own `ARCH=arm64-universal` is the same design and cannot replace this one
([ADR 0053](0053-the-engine-is-stockfish-19.md)).

## What it buys: about 2.5%

Measured with sf_18 on the development Mac on 2026-11-21, `chessmirror-cli analyse` from the start
position to depth 25 on one thread, the mean of five interleaved runs: 1280k nodes per second
before, 1313k after. Dotprod speeds up only the small affine layers, about a tenth of the search;
the accumulator updates that dominate are the same in both builds. The gain is small, but it costs
only about 640 KB of binary.

## A check, so a build setting cannot bring it back

A dot-product instruction in the armv8 build is the A12 crash again, and it would arrive silently: a
later flag, a compiler that emits `sdot` from a plain loop, or the linker taking a shared function
from the dotprod objects. So `scripts/dotprod-confined.sh` reads the *linked* binary, in the gate
and before a build goes to a device or the store.

## Not changed

The two search threads and the hash size in `EngineService.Configuration` stay as they are. Those
are a battery and heat decision, not this one.
