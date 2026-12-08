# The import sheet has a door per site, and remembers who came through

The import sheet had two doors, a link and a lichess username, both typed fresh every time. The
sheet is the thing done before a flight, and a flight is not the moment to remember how a handle
is spelt. Players here also play on chess.com, which has a public archive per player per month,
and on 国象联盟, which has no export but whose share link *is* the game.

**So there is a door per site — lichess, chess.com, 国象联盟 — and the plain link door beside
them, and the sheet remembers.** Every door feeds one pipeline: text, split, plan, files.

What the sheet remembers: per site, the names that have fetched games, newest first, at most four;
the count; the door. A name is kept only after it has fetched something: a misspelling that failed
is not an account. The button says whose games it is about to fetch, so the wrong account is
caught before the network is asked.

**A failure about a person carries the site and the name as typed**, because the reader is checking
their own spelling. The way on is the fetch with a corrected name, not the same input again.

**The side whose mistakes are kept is the account's.** Through a player's door every game is that
account's, so a row is told from their side and opening it records their side without asking.
Through a link nobody is known, and opening it still asks.

There is no 国象联盟 username door: the site has no endpoint for one, and a door that asks for what
cannot be answered is worse than no door.

## 入库 is one press, and the list stays

Opening games one at a time meant ten downloads for ten games. One button writes every game not
already in the library and **puts each one in the library's review chain at once**: the player
pressed for the lot, and a batch pulled before a flight should be judged by the time the plane is
up (docs/adr/0044). The sheet stays open, and each row says how far its Review has got.

## The 本人账号 is pulled every day, without a press

A player who has to open the sheet to get their own games in has games that are not in. The
account that last fetched through a site's door is the player's own, and 自动拉局 pulls its new
games once a day and on request. Striking the name off the chips is how it is stopped.

**A pull carries on from a point, not a count**: each account keeps where its last pull reached,
and a pull asks only for what came after it, at most fifty games. Carrying on from the newest game
in the library instead would bring a deleted game back.

**What it pulls is judged at once**, as 入库's is: a game pulled but not judged puts nothing in the
日课.
