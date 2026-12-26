import ChessmirrorKit
import ChessmirrorKitTesting
import Compression
import Foundation
import Testing

/// A two-chapter study in the shape lichess exports: one PGN, `[ChapterName]` and `[StudyName]`
/// on every chapter. The second chapter has no `White`/`Black` — real chapters often do not,
/// and the name chain has to work without them.
private let twoChapterStudy = """
[Event "Wood Pecker 1-47"]
[Site "https://lichess.org/study/HgiqcIqW/0fg3fROm"]
[Date "2021.??.??"]
[Round "1"]
[White "Sunfmin"]
[Black "Stockfish 14"]
[Result "*"]
[ChapterName "1"]
[StudyName "Wood Pecker 1-47"]
[ChapterMode "normal"]

1. e4 e5 2. Nf3 *

[Event "Wood Pecker 1-47"]
[Site "https://lichess.org/study/HgiqcIqW/0fg3fROm"]
[Date "2021.??.??"]
[Round "2"]
[Result "*"]
[ChapterName "2"]
[StudyName "Wood Pecker 1-47"]
[ChapterMode "normal"]

1. d4 d5 2. c4 *
"""

/// One game's worth of tags, for building fixtures that need a known shape.
private func chapter(_ name: String, movetext: String = "1. e4 *") -> String {
    """
    [Event "Something"]
    [Site "Somewhere"]
    [Date "2026.08.12"]
    [Round "-"]
    [White "A"]
    [Black "B"]
    [Result "*"]
    [ChapterName "\(name)"]

    \(movetext)
    """
}

// ------------------------------------------------------------------- URLs

@Test("a lichess study page maps to itself and its study-level .pgn export")
func lichessStudyGetsAPGNVariant() {
    let candidates = PGNImport.candidateURLs(for: "lichess.org/study/HgiqcIqW")
    #expect(
        candidates?.map(\.absoluteString)
            == [
                "https://lichess.org/study/HgiqcIqW",
                "https://lichess.org/study/HgiqcIqW.pgn",
            ]
    )
}

@Test("a chapter page and a fragment still name the study, not the chapter")
func chapterURLsFallThroughToTheWholeStudy() {
    let candidates = PGNImport.candidateURLs(
        for: "https://lichess.org/study/HgiqcIqW/0fg3fROm#12"
    )
    #expect(
        candidates?.map(\.absoluteString)
            == [
                "https://lichess.org/study/HgiqcIqW/0fg3fROm#12",
                "https://lichess.org/study/HgiqcIqW.pgn",
            ]
    )
}

@Test("a URL that is already the export is tried as it stands")
func alreadyAPGNStaysOneCandidate() {
    #expect(
        PGNImport.candidateURLs(for: "https://lichess.org/study/HgiqcIqW.pgn")?.map(\.absoluteString)
            == ["https://lichess.org/study/HgiqcIqW.pgn"]
    )
}

@Test("a non-lichess PGN link is fetched as given")
func otherSitesPassThrough() {
    #expect(
        PGNImport.candidateURLs(for: "https://example.com/games/game.pgn")?.map(\.absoluteString)
            == ["https://example.com/games/game.pgn"]
    )
}

@Test("anything that is not a link is refused up front")
func notALinkIsNil() {
    #expect(PGNImport.candidateURLs(for: "") == nil)
    #expect(PGNImport.candidateURLs(for: "not a link") == nil)
    #expect(PGNImport.candidateURLs(for: "file:///etc/passwd") == nil)
}

// --------------------------------------------------------------- splitting

@Test("a multi-game PGN splits into one parseable block per chapter")
func studySplitsPerChapter() throws {
    let blocks = PGN.split(twoChapterStudy)
    #expect(blocks.count == 2)
    for block in blocks {
        let pgn = try PGN(parsing: block)
        #expect(pgn.tag("ChapterName") != nil)
    }
}

@Test("chapters are found without a blank line between them")
func splitsWithoutBlankLines() throws {
    let text = """
        [Event "A"]
        [ChapterName "1"]

        1. e4 *
        [Event "A"]
        [ChapterName "2"]

        1. d4 *
        """
    let blocks = PGN.split(text)
    #expect(blocks.count == 2)
    #expect(try PGN(parsing: blocks[0]).tag("ChapterName") == "1")
    #expect(try PGN(parsing: blocks[1]).tag("ChapterName") == "2")
}

@Test("a chapter with no moves is still its own game")
func emptyChapterStillSplits() throws {
    let text = """
        [Event "A"]
        [ChapterName "1"]

        [Event "A"]
        [ChapterName "2"]

        1. d4 *
        """
    let blocks = PGN.split(text)
    #expect(blocks.count == 2)
    let empty = try PGN(parsing: blocks[0])
    #expect(empty.game.plies.isEmpty)
    #expect(empty.tag("ChapterName") == "1")
    #expect(try PGN(parsing: blocks[1]).tag("ChapterName") == "2")
}

@Test("a bracket line inside a comment or a variation never starts a new game")
func commentBracketsDoNotSplit() throws {
    let text = """
        [Event "A"]

        1. e4 {a comment
        [that starts a line with a bracket]
        it ends} e5 2. Nf3 (2. Nc3
        [%cal Gb1c3]
        2... Nc6) 2... Nc6 *
        """
    let blocks = PGN.split(text)
    #expect(blocks.count == 1, "the [ lines sit at depth one; they are content, not tags")
    let pgn = try PGN(parsing: blocks[0])
    #expect(pgn.game.plies.map(\.san) == ["e4", "e5", "Nf3", "Nc6"])
}

@Test("trailing newlines and whitespace-only text split into nothing")
func blankTextSplitsIntoNothing() {
    #expect(PGN.split("") == [])
    #expect(PGN.split("\n\n  \n") == [])
}

// ---------------------------------------------------------------- reading

@Test("chapters parse with their names")
func chaptersReadNames() {
    let (chapters, unreadable) = PGNImport.chapters(in: twoChapterStudy)
    #expect(chapters.map(\.name) == ["1", "2"])
    #expect(chapters.map(\.id) == [1, 2])
    #expect(unreadable == 0)
}

@Test("a chapter that will not parse is counted, not fatal")
func unreadableChaptersAreCounted() throws {
    // The first chapter's first move is illegal — no piece can go to e5 from the start —
    // so it cannot parse; the second is a fine game and must come through anyway.
    let text = chapter("broken", movetext: "1. e5 *") + "\n" + chapter("fine")
    let (chapters, unreadable) = PGNImport.chapters(in: text)
    #expect(chapters.map(\.name) == ["fine"])
    #expect(unreadable == 1)
}

// ------------------------------------------------------------------ naming

@Test(
    "the chapter name chain runs ChapterName, Event, players, Date, then position",
    .speaking(.chinese)
)
func nameFallbackChain() throws {
    func pgn(
        chapterName: String? = nil, event: String = "?", white: String = "?",
        black: String = "?", date: String? = nil
    ) -> PGN {
        var tags: [PGN.Tag] = [
            PGN.Tag("Event", event), PGN.Tag("White", white), PGN.Tag("Black", black)
        ]
        if let chapterName { tags.append(PGN.Tag("ChapterName", chapterName)) }
        if let date { tags.append(PGN.Tag("Date", date)) }
        return PGN(game: Game(startFEN: PGN.standardStartFEN)!, tags: tags)
    }

    #expect(
        PGNImport.name(for: pgn(chapterName: "第一题"), chapter: 7) == "第一题",
        "ChapterName is the name for exactly this game"
    )
    #expect(
        PGNImport.name(for: pgn(event: "Wood Pecker"), chapter: 7) == "Wood Pecker",
        "Event names the set the game belongs to"
    )
    #expect(
        PGNImport.name(for: pgn(white: "卡尔森", black: "丁立人"), chapter: 7)
            == "卡尔森 对 丁立人"
    )
    #expect(
        PGNImport.name(for: pgn(date: "2021.03.05"), chapter: 7) == "2021.03.05",
        "with no players named, the date is what the game is"
    )
    #expect(
        PGNImport.name(for: pgn(), chapter: 7) == "第 7 章",
        "and with nothing at all, its place in the study is the one true name"
    )
}

@Test("a whole study of unknown players falls to the date rather than one shared name")
func unknownPlayersAreNotAName() throws {
    let pgn = PGN(
        game: Game(startFEN: PGN.standardStartFEN)!,
        tags: [PGN.Tag("Event", "?"), PGN.Tag("Date", "2026.01.02")]
    )
    #expect(PGNImport.name(for: pgn, chapter: 1) == "2026.01.02")
}

// ------------------------------------------------------------------- dedup

@Test("chapters a game already stands in for are skipped, inside and against the plan")
func dedupSkipsByName() {
    func chapter(_ name: String) -> PGNImport.ImportChapter {
        PGNImport.ImportChapter(
            id: 0, name: name,
            pgn: PGN(game: Game(startFEN: PGN.standardStartFEN)!, tags: [PGN.Tag("ChapterName", name)])
        )
    }

    let (kept, skipped) = PGNImport.toWrite(
        [chapter("1"), chapter("2")], avoiding: ["1"]
    )
    #expect(kept.map(\.name) == ["2"])
    #expect(skipped == 1)

    // Two chapters with one name cannot become two files that read identically.
    let (deduped, skippedTwins) = PGNImport.toWrite(
        [chapter("1"), chapter("1"), chapter("2")], avoiding: []
    )
    #expect(deduped.map(\.name) == ["1", "2"])
    #expect(skippedTwins == 1)
}

// ----------------------------------------------------------------- session

@MainActor
@Test("candidates are tried in order, and an HTML page falls through to the .pgn")
func sessionWalksCandidatesInOrder() async {
    let fetcher = ScriptedFetcher([
        "https://lichess.org/study/HgiqcIqW": .success("<!DOCTYPE html><html>a page</html>"),
        "https://lichess.org/study/HgiqcIqW.pgn": .success(twoChapterStudy),
    ])
    let session = ImportSession(fetcher: fetcher)
    await session.run("lichess.org/study/HgiqcIqW")

    #expect(
        fetcher.askedURLs.map(\.absoluteString)
            == [
                "https://lichess.org/study/HgiqcIqW",
                "https://lichess.org/study/HgiqcIqW.pgn",
            ],
        "the page itself first, its export second"
    )
    guard case .ready(let plan) = session.phase else {
        Issue.record("expected a ready plan, got \(session.phase)")
        return
    }
    #expect(plan.chapters.count == 2)
}

@MainActor
@Test("a lichess 403 reads as the study not being public")
func privateStudyIsNamed() async {
    let fetcher = ScriptedFetcher([
        "https://lichess.org/study/3g1TDUO0": .failure(.privateStudy),
        "https://lichess.org/study/3g1TDUO0.pgn": .failure(.privateStudy),
    ])
    let session = ImportSession(fetcher: fetcher)
    await session.run("https://lichess.org/study/3g1TDUO0")

    #expect(session.phase == .failed(.privateStudy))
}

@MainActor
@Test("when every candidate fails the last failure is the one shown")
func lastFailureWins() async {
    let fetcher = ScriptedFetcher([
        "https://example.com/game.pgn": .failure(.network("离线了"))
    ])
    let session = ImportSession(fetcher: fetcher)
    await session.run("https://example.com/game.pgn")

    #expect(session.phase == .failed(.network("离线了")))
}

@MainActor
@Test("a PGN with no readable game is not an empty success")
func noReadableGamesIsAFailure() async {
    let fetcher = ScriptedFetcher([
        "https://example.com/game.pgn": .success(chapter("broken", movetext: "1. e5 *"))
    ])
    let session = ImportSession(fetcher: fetcher)
    await session.run("https://example.com/game.pgn")

    #expect(session.phase == .failed(.noReadableGames))
}

@MainActor
@Test("input that is not a link fails before anything is fetched")
func notALinkFailsFast() async {
    let fetcher = ScriptedFetcher()
    let session = ImportSession(fetcher: fetcher)
    await session.run("not a link")

    #expect(session.phase == .failed(.notALink))
    #expect(fetcher.askedURLs.isEmpty)
}

// ------------------------------------------------------------------ apply

@MainActor
@Test("applying a plan writes one tagged file per chapter into the collection")
func applyWritesTaggedFiles() async throws {
    let tempDir = URL(filePath: NSTemporaryDirectory())
        .appending(path: "chessmirror-import-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let library = GameLibrary(folder: GameFolder(url: tempDir))
    let session = ImportSession(
        fetcher: ScriptedFetcher([
            "https://lichess.org/study/HgiqcIqW.pgn": .success(twoChapterStudy)
        ])
    )
    await session.run("https://lichess.org/study/HgiqcIqW.pgn")

    let outcome = try #require(session.apply(into: library))
    #expect(outcome.imported == 2)
    #expect(outcome.skipped == 0)
    #expect(outcome.unreadable == 0)

    library.reload()
    #expect(library.entries.count == 2)
    #expect(Set(library.entries.compactMap(\.name)) == ["1", "2"])
    for entry in library.entries {
        #expect(entry.origin == .imported)
    }
}

@MainActor
@Test("importing the same study again skips every chapter already standing there")
func reimportSkipsByName() async throws {
    let tempDir = URL(filePath: NSTemporaryDirectory())
        .appending(path: "chessmirror-import-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let library = GameLibrary(folder: GameFolder(url: tempDir))
    let first = ImportSession(
        fetcher: ScriptedFetcher([
            "https://lichess.org/study/HgiqcIqW.pgn": .success(twoChapterStudy)
        ])
    )
    await first.run("https://lichess.org/study/HgiqcIqW.pgn")
    _ = try #require(first.apply(into: library))

    // The same study, the same door, again — and the names are what identify the games.
    let again = ImportSession(
        fetcher: ScriptedFetcher([
            "https://lichess.org/study/HgiqcIqW.pgn": .success(twoChapterStudy)
        ])
    )
    await again.run("https://lichess.org/study/HgiqcIqW.pgn")
    let outcome = try #require(again.apply(into: library))
    #expect(outcome.imported == 0)
    #expect(outcome.skipped == 2)

    library.reload()
    #expect(library.entries.count == 2, "no doubles, no files added")
}

// ------------------------------------------------------------ imported games

@Test("the imported origin round-trips through the Source tag", .speaking(.chinese))
func importedOriginReadsBack() throws {
    let entry = GameLibrary.Entry(
        url: URL(filePath: "/games/x.pgn"),
        pgn: PGN(
            game: Game(startFEN: PGN.standardStartFEN)!,
            tags: [PGN.Tag(PGN.Tags.source, GameOrigin.imported.tagValue)]
        ),
        modified: Date()
    )
    #expect(entry.origin == .imported)
    #expect(entry.origin.label == "导入")
    #expect(entry.origin.symbol == "link")

    let untagged = GameLibrary.Entry(
        url: URL(filePath: "/games/y.pgn"),
        pgn: PGN(game: Game(startFEN: PGN.standardStartFEN)!),
        modified: Date()
    )
    #expect(untagged.origin == .fresh)
}

@MainActor
@Test("an imported game played on becomes this app's file, and still remembers where it came from")
func importedGamePlayedOnKeepsItsOrigin() throws {
    let entry = GameLibrary.Entry(
        url: URL(filePath: "/games/x.pgn"),
        pgn: PGN(
            game: Game(startFEN: PGN.standardStartFEN)!,
            tags: [
                PGN.Tag("Event", "Wood Pecker"),
                PGN.Tag(PGN.Tags.source, GameOrigin.imported.tagValue),
            ]
        ),
        modified: Date()
    )
    let session = try #require(GameSession.opened(entry).session)
    #expect(session.origin == .imported)

    let move = try #require(session.viewed.state.legalMoves.first)
    session.play(move)
    #expect(
        session.pgn.tag("Event") == "Chessmirror",
        "the Event somebody else's file carried named their tournament; this one is ours"
    )
    #expect(
        session.pgn.tag(PGN.Tags.source) == "imported",
        "and where the game came from is the part worth keeping"
    )
}

// -------------------------------------------------------------- lichess games

/// One game as lichess exports it: the tags it writes, the `Site` that is the game's own URL,
/// and evals in the shape it writes them — braces with spaces inside, and a bare `0.2`.
private let oneLichessGame = """
    [Event "Rated Blitz game"]
    [Site "https://lichess.org/hf3Zpe5R"]
    [Date "2026.08.30"]
    [White "sunfmin"]
    [Black "DrNykterstein"]
    [Result "0-1"]
    [UTCDate "2026.08.30"]
    [UTCTime "21:14:03"]
    [WhiteElo "1520"]
    [BlackElo "2890"]
    [TimeControl "300+0"]
    [ECO "C50"]
    [Opening "Italian Game"]
    [Termination "Normal"]

    1. e4 { [%eval 0.24] } e5 { [%eval 0.31] } 2. Nf3 { [%eval 0.22] } Nc6 { [%eval 0.25] } 3. Bc4 { [%eval 0.18] } Nf6 { [%eval 0.2] } 0-1
    """

/// Two of somebody's games, as the user endpoint hands them over: newest first, one broken.
private let twoLichessGames = """
    [Event "Rated Blitz game"]
    [Site "https://lichess.org/hf3Zpe5R"]
    [White "sunfmin"]
    [Black "DrNykterstein"]
    [Result "0-1"]
    [UTCDate "2026.08.30"]
    [UTCTime "21:14:03"]

    1. e4 e5 2. Nf3 Nc6 0-1

    [Event "Rated Blitz game"]
    [Site "https://lichess.org/QQQQwwww"]
    [White "sunfmin"]
    [Black "penguingm1"]
    [Result "1-0"]
    [UTCDate "2026.08.29"]
    [UTCTime "09:02:11"]

    1. d4 d5 2. Nc3 Nf6 1-0
    """

private let exportOfOneGame =
    "https://lichess.org/game/export/hf3Zpe5R?evals=true&clocks=false"

@Test("a link to one game maps to its export, with or without a colour on the end")
func gameLinkMapsToItsExport() throws {
    let plain = try #require(PGNImport.candidateURLs(for: "https://lichess.org/hf3Zpe5R"))
    #expect(plain.map(\.absoluteString) == [exportOfOneGame])

    // The link a person copies out of the browser while watching it back as Black.
    let coloured = try #require(PGNImport.candidateURLs(for: "https://lichess.org/hf3Zpe5R/black"))
    #expect(coloured.map(\.absoluteString) == [exportOfOneGame])

    // A player's own link carries four more characters of private token; the game is the first
    // eight, which is what the export answers to.
    let mine = try #require(PGNImport.candidateURLs(for: "lichess.org/hf3Zpe5RabCd/white"))
    #expect(mine.map(\.absoluteString) == [exportOfOneGame])
}

@Test("the site's own pages are not read as game ids")
func sitePagesAreNotGames() throws {
    for page in ["https://lichess.org/training", "https://lichess.org/analysis"] {
        let candidates = try #require(PGNImport.candidateURLs(for: page))
        #expect(candidates.map(\.absoluteString) == [page], "\(page) is a page, not a game")
    }
    // Wrong shape rather than a reserved word: a name, and a path too deep to be a game.
    for page in ["https://lichess.org/@/sunfmin", "https://lichess.org/hf3Zpe5R/black/x"] {
        let candidates = try #require(PGNImport.candidateURLs(for: page))
        #expect(candidates.count == 1)
        #expect(!candidates[0].absoluteString.contains("/game/export/"))
    }
}

@MainActor
@Test("one game link imports that game, named by who played it and when", .speaking(.chinese))
func oneGameImports() async throws {
    let session = ImportSession(
        fetcher: ScriptedFetcher([exportOfOneGame: .success(oneLichessGame)])
    )
    await session.run("https://lichess.org/hf3Zpe5R/black")

    guard case .ready(let plan) = session.phase else {
        Issue.record("expected a plan, got \(session.phase)")
        return
    }
    #expect(plan.chapters.count == 1)
    #expect(plan.unreadable == 0)
    #expect(
        plan.chapters[0].name == "sunfmin 对 DrNykterstein · 2026.08.30 21:14",
        "not 「Rated Blitz game」, which every game of the day is called"
    )
    #expect(plan.chapters[0].identity == "lichess:hf3Zpe5R", "and the game's own URL identifies it")
    #expect(plan.chapters[0].pgn.game.plies.count == 6)
}

@Test("evaluations that came with a game stay the other site's numbers")
func importedEvalsAreNotOurs() throws {
    let pgn = try PGN(parsing: oneLichessGame)

    #expect(!pgn.game.isReviewed, "no [ReviewDepth], so nothing here may be called a mistake")
    #expect(pgn.game.reviewScore(atPly: 1) == nil)
    #expect(pgn.game.plies[0].evaluation == nil, "this app has not looked at this game")
    #expect(
        pgn.game.plies[0].importedEvaluation == .centipawns(24),
        "lichess's number, in lichess's shape: braces with spaces in them"
    )
    #expect(pgn.game.plies[5].importedEvaluation == .centipawns(20), "and a bare 0.2 is 20")
    #expect(pgn.game.quality(atPly: 1) == nil, "so no move in it can be called a mistake")
}

@Test("a username and a count make one URL (the clamp is FetchPlan.recent's)")
func recentGamesURL() throws {
    let ten = try #require(PGNImport.recentGamesURL(user: "sunfmin", count: 10))
    #expect(ten.absoluteString.hasPrefix("https://lichess.org/api/games/user/sunfmin?max=10"))
    #expect(ten.absoluteString.contains("sort=dateDesc"), "recent means newest first")

    #expect(
        PGNImport.recentGamesURL(user: "@sunfmin", count: 5)?.path == "/api/games/user/sunfmin",
        "the @ people type in front of a handle is not part of it"
    )

    for notAName in ["", "  ", "two names", "https://lichess.org/@/sunfmin", "a/b"] {
        #expect(PGNImport.recentGamesURL(user: notAName, count: 5) == nil, "\(notAName)")
    }
}

@MainActor
@Test("a username and a count land that many recent games in one collection", .speaking(.chinese))
func recentGamesImport() async throws {
    let url = try #require(PGNImport.recentGamesURL(user: "sunfmin", count: 2))
    let session = ImportSession(
        fetcher: ScriptedFetcher([url.absoluteString: .success(twoLichessGames)])
    )
    await session.recent(of: "sunfmin", count: 2)

    guard case .ready(let plan) = session.phase else {
        Issue.record("expected a plan, got \(session.phase)")
        return
    }
    #expect(plan.chapters.count == 2)
    #expect(plan.chapters.map(\.identity) == ["lichess:hf3Zpe5R", "lichess:QQQQwwww"])
    #expect(plan.chapters[0].name.contains("DrNykterstein"))
    #expect(plan.chapters[1].name.contains("penguingm1"), "two games, two names")
}

@MainActor
@Test("a game already in the library is skipped, so importing twice adds nothing")
func reimportingGamesAddsNothing() async throws {
    let tempDir = URL(filePath: NSTemporaryDirectory())
        .appending(path: "chessmirror-games-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let library = GameLibrary(folder: GameFolder(url: tempDir))
    let url = try #require(PGNImport.recentGamesURL(user: "sunfmin", count: 2))
    func run() async -> ImportSession {
        let session = ImportSession(
            fetcher: ScriptedFetcher([url.absoluteString: .success(twoLichessGames)])
        )
        await session.recent(of: "sunfmin", count: 2)
        return session
    }

    let first = try #require(await run().apply(into: library))
    #expect(first.imported == 2)

    // The same two games again — and renamed in between, because the identity is the game's own
    // URL and not what anybody has since called it.
    library.reload()
    let renamed = try #require(library.entries.first)
    library.rename(renamed, to: "那局漏着")

    let again = try #require(await run().apply(into: library))
    #expect(again.imported == 0)
    #expect(again.skipped == 2)

    library.reload()
    #expect(library.entries.count == 2, "no doubles, no files added")
}

@MainActor
@Test("a game in the batch that will not parse is counted and skipped, never fatal")
func oneBrokenGameIsNotFatal() async throws {
    let broken = twoLichessGames + "\n\n[Event \"Rated Blitz game\"]\n\n1. e4 e5 2. Qz9 1-0\n"
    let url = try #require(PGNImport.recentGamesURL(user: "sunfmin", count: 3))
    let session = ImportSession(
        fetcher: ScriptedFetcher([url.absoluteString: .success(broken)])
    )
    await session.recent(of: "sunfmin", count: 3)

    guard case .ready(let plan) = session.phase else {
        Issue.record("expected a plan, got \(session.phase)")
        return
    }
    #expect(plan.chapters.count == 2)
    #expect(plan.unreadable == 1, "counted, and the report says so")
}

@Test("an HTTP status becomes the failure that names what happened", .speaking(.chinese))
func statusesAreNamed() throws {
    let game = try #require(URL(string: exportOfOneGame))
    let study = try #require(URL(string: "https://lichess.org/study/HgiqcIqW.pgn"))
    let user = try #require(PGNImport.recentGamesURL(user: "nobody", count: 5))
    let elsewhere = try #require(URL(string: "https://example.com/game.pgn"))

    #expect(PGNImport.Error.from(status: 404, url: game) == .missingGame)
    #expect(PGNImport.Error.from(status: 403, url: game) == .privateGame)
    #expect(PGNImport.Error.from(status: 403, url: study) == .privateStudy)
    #expect(PGNImport.Error.from(status: 404, url: user) == .unknownPlayer(.lichess, "nobody"))
    #expect(PGNImport.Error.from(status: 500, url: game) == .http(500))
    #expect(
        PGNImport.Error.from(status: 403, url: elsewhere) == .http(403),
        "only lichess's statuses mean lichess's things"
    )

    // Each one says what happened, in its own words.
    #expect(PGNImport.Error.missingGame.alert.title.contains("找不到"))
    #expect(PGNImport.Error.privateGame.alert.message.contains("不对外"))
    #expect(PGNImport.Error.unknownPlayer(.lichess, "nobody").alert.title.contains("lichess 上没有 nobody"))
}

/// The silences of an import — an account with no games, a share link cut short, a list of
/// months the site garbled, a download with no game in it — each say which one it was, with the
/// site and the name in their places, never one another's words.
@Test("each way an import comes back empty says which way, naming the site and the account", .speaking(.chinese))
func emptyImportsSayWhy() {
    let noGames = PGNImport.Error.noGames(.chessCom, "sunfmin").alert
    #expect(noGames.title == "sunfmin 在 chess.com 上没有对局", "the name first, then the site")
    #expect(noGames.message.contains("最近几个月没下过棋"))

    let share = PGNImport.Error.unreadableShare.alert
    #expect(share.title == "这条分享链接读不出来")
    #expect(share.message.contains("重新复制"))

    let archives = PGNImport.Error.unreadableArchives(.chessCom, "sunfmin").alert
    #expect(archives.title == "读不到 sunfmin 的对局列表")
    #expect(archives.message.hasPrefix("chess.com 回了东西，但不是 sunfmin 的对局列表"))

    let unreadable = PGNImport.Error.noReadableGames.alert
    #expect(unreadable.title == "没有能读出来的棋局")
    #expect(unreadable.message.contains("没有一局能读出来"))
}

@MainActor
@Test("an unavailable game is an honest error, and a bad username never reaches the network")
func honestFailures() async throws {
    let fetcher = ScriptedFetcher([exportOfOneGame: .failure(.missingGame)])
    let session = ImportSession(fetcher: fetcher)
    await session.run("https://lichess.org/hf3Zpe5R")
    #expect(session.phase == .failed(.missingGame))

    let quiet = ScriptedFetcher([:])
    let refused = ImportSession(fetcher: quiet)
    await refused.recent(of: "not a username", count: 5)
    #expect(refused.phase == .failed(.notAPlayer(.lichess)))
    #expect(quiet.askedURLs.isEmpty, "nothing was asked of the network")
}

// ------------------------------------------------------------------ chess.com

/// One month of somebody's chess.com games, in the shape the monthly archive hands them over:
/// oldest first, clocks in the comments, black's moves numbered again, and `Link` naming the game.
private let chessComMonth = """
[Event "Live Chess"]
[Site "Chess.com"]
[Date "2026.08.29"]
[Round "-"]
[White "penguingm1"]
[Black "sunfmin"]
[Result "1-0"]
[UTCDate "2026.08.29"]
[UTCTime "09:02:11"]
[TimeControl "180"]
[Link "https://www.chess.com/game/live/100000001"]

1. d4 {[%clk 0:02:59.9]} 1... d5 {[%clk 0:02:58.1]} 2. c4 {[%clk 0:02:58]} 1-0

[Event "Live Chess"]
[Site "Chess.com"]
[Date "2026.08.30"]
[Round "-"]
[White "sunfmin"]
[Black "Hikaru"]
[Result "0-1"]
[UTCDate "2026.08.30"]
[UTCTime "21:14:03"]
[TimeControl "180"]
[Link "https://www.chess.com/game/live/100000002"]

1. e4 {[%clk 0:02:59.9]} 1... e5 {[%clk 0:02:58.1]} 2. Nf3 {[%clk 0:02:58]} 0-1
"""

private let chessComArchivesList = """
{"archives":["https://api.chess.com/pub/player/sunfmin/games/2026/07","https://api.chess.com/pub/player/sunfmin/games/2026/08"]}
"""

@Test("a chess.com username makes the archives URL, lowercased the way the site spells it")
func chessComURLs() throws {
    let archives = try #require(PGNImport.chessComArchivesURL(user: "@SunFmin"))
    #expect(archives.absoluteString == "https://api.chess.com/pub/player/sunfmin/games/archives")
    #expect(PGNImport.chessComArchivesURL(user: "two names") == nil)
}

@MainActor
@Test("chess.com games come newest first, from the newest month back", .speaking(.chinese))
func chessComImport() async throws {
    let fetcher = ScriptedFetcher([
        "https://api.chess.com/pub/player/sunfmin/games/archives": .success(chessComArchivesList),
        "https://api.chess.com/pub/player/sunfmin/games/2026/08/pgn": .success(chessComMonth),
    ])
    let session = ImportSession(fetcher: fetcher)
    await session.recent(of: "SunFmin", count: 2, on: .chessCom)

    guard case .ready(let plan) = session.phase else {
        Issue.record("expected a plan, got \(session.phase)")
        return
    }
    #expect(plan.chapters.map(\.identity) == ["chesscom:100000002", "chesscom:100000001"])
    #expect(plan.chapters[0].name == "sunfmin 对 Hikaru · 2026.08.30 21:14", "named by who and when, not 「Live Chess」")
    #expect(fetcher.askedURLs.count == 2, "two games wanted, two found in the newest month, July never asked for")
    #expect(plan.chapters[0].pgn.game.plies.count == 3, "the clocks in the comments do not stop the moves reading")
}

@MainActor
@Test("a chess.com name nobody has is said back as typed, and an idle account says it has nothing", .speaking(.chinese))
func chessComFailures() async throws {
    let archives = try #require(PGNImport.chessComArchivesURL(user: "SunFmn"))
    #expect(
        PGNImport.Error.from(status: 404, url: archives) == .unknownPlayer(.chessCom, "sunfmn"),
        "the site's 404 on a player's page is a player it does not have"
    )
    let nobody = ImportSession(fetcher: ScriptedFetcher([
        archives.absoluteString: .failure(.unknownPlayer(.chessCom, "sunfmn"))
    ]))
    await nobody.recent(of: "SunFmn", count: 5, on: .chessCom)
    #expect(
        nobody.phase == .failed(.unknownPlayer(.chessCom, "SunFmn")),
        "said back as typed, not as the URL lowercased it"
    )
    #expect(PGNImport.Error.unknownPlayer(.chessCom, "SunFmn").alert.title == "chess.com 上没有 SunFmn")

    let idle = ImportSession(fetcher: ScriptedFetcher([
        "https://api.chess.com/pub/player/sunfmin/games/archives": .success("{\"archives\":[]}")
    ]))
    await idle.recent(of: "sunfmin", count: 5, on: .chessCom)
    #expect(idle.phase == .failed(.noGames(.chessCom, "sunfmin")))

    let refused = ImportSession(fetcher: ScriptedFetcher([:]))
    await refused.recent(of: "not a name", count: 5, on: .chessCom)
    #expect(refused.phase == .failed(.notAPlayer(.chessCom)))
    #expect(PGNImport.Error.notAPlayer(.chessCom).alert.message.contains("chess.com 用户名，比如 Hikaru"))
}

// ------------------------------------------------------------------ 国象联盟

/// A 国象联盟 share link: the game itself, brotli-compressed JSON in the fragment, made the way
/// the site's own viewer expects to read it.
let chesseaseShareLink =
    "https://app.chessease.net/pgn/#G-YAAJwFdmN1cVGSZ7WdDBdbPv1N8sd_rCZ2cSB7excYTj1ZCeFBkij2ZATWTXA1CIxLTFte-t1FkQZAFUVaYIvGOLKB2_ATb6HuoBEdJw74EE_Yhdvu29gwnvfXQyRItxgbXHqyqGHpPzcnb1cKxLDwEL-6AzyQuUf-7DxLaEiaviabnNZoLYqJOi2qbZoJKktpkzQQGOATWSqpMUJjg-SuLg"

@Test("a 国象联盟 share link carries its game, and is read without a download")
func chesseaseLinkDecodes() throws {
    let pgn = try #require(try PGNImport.chesseaseGame(in: chesseaseShareLink)?.get())
    #expect(pgn.contains("[White \"棋镜\"]"))
    #expect(pgn.contains("3. Bb5 a6 1-0"))

    #expect(PGNImport.chesseaseGame(in: "https://lichess.org/study/HgiqcIqW") == nil, "not a 国象联盟 link at all")
    #expect(PGNImport.chesseaseGame(in: "app.chessease.net/pgn/#") == .failure(.unreadableShare))
    let shortest = "https://app.chessease.net/pgn/#".count
    for length in shortest..<chesseaseShareLink.count {
        #expect(
            PGNImport.chesseaseGame(in: String(chesseaseShareLink.prefix(length))) == .failure(.unreadableShare),
            "a link cut short at \(length) says so"
        )
    }
}

@Test("a 国象联盟 game longer than one buffer of the decoder comes back whole")
func aLongChesseaseGameDecodes() throws {
    let comment = (0..<30_000).map { "n\($0)" }.joined(separator: " ")
    let pgn = "[White \"棋镜\"]\n\n1. e4 {\(comment)} 1... e5 1-0"
    let json = try JSONSerialization.data(withJSONObject: ["p": pgn])
    try #require(json.count > 2 * 64 * 1024)
    var packed = Data(count: json.count)
    let size = packed.withUnsafeMutableBytes { out in
        json.withUnsafeBytes { raw in
            compression_encode_buffer(
                out.bindMemory(to: UInt8.self).baseAddress!, out.count,
                raw.bindMemory(to: UInt8.self).baseAddress!, raw.count, nil, COMPRESSION_BROTLI)
        }
    }
    try #require(size > 0)
    let fragment = packed.prefix(size).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")

    #expect(PGNImport.chesseaseGame(in: "https://app.chessease.net/pgn/#" + fragment) == .success(pgn))
}

@MainActor
@Test("a 国象联盟 share link lands as one game, named by its players", .speaking(.chinese))
func chesseaseImport() async throws {
    let quiet = ScriptedFetcher([:])
    let session = ImportSession(fetcher: quiet)
    await session.run(chesseaseShareLink)
    guard case .ready(let plan) = session.phase else {
        Issue.record("expected a plan, got \(session.phase)")
        return
    }
    #expect(plan.chapters.count == 1)
    #expect(plan.chapters[0].name == "国象联盟 快棋", "the Event names it, as a study's would")
    #expect(plan.chapters[0].pgn.tag("Black") == "小马")
    #expect(quiet.askedURLs.isEmpty, "nothing was asked of the network")
}

@Test("a game waiting for its Review says so, and one being judged says how far", .speaking(.chinese))
func scoringStatusSaysHowFar() {
    #expect(PGNImport.Status.scoring(.init(judged: 0, total: 0)).label == "排队分析")
    #expect(PGNImport.Status.scoring(.init(judged: 0, total: 5)).label == "分析中 0/5")
    #expect(PGNImport.Status.scoring(.init(judged: 2, total: 5)).label == "分析中 2/5")
}

@Test("an account's side, verdict and time are read off the game", .speaking(.chinese))
func accountSideAndVerdict() throws {
    let pgn = try PGN(parsing: chessComMonth.components(separatedBy: "\n\n[Event").first!)
    #expect(PGNImport.side(of: "SUNFMIN", in: pgn) == .black, "case does not count")
    #expect(PGNImport.side(of: "@penguingm1", in: pgn) == .white, "nor the @")
    #expect(PGNImport.side(of: "nobody", in: pgn) == nil)
    #expect(PGNImport.verdict(for: .black, in: pgn) == "负")
    #expect(PGNImport.verdict(for: .white, in: pgn) == "胜")
    #expect(PGNImport.playedAt(pgn) == "2026.08.29 09:02")

    let study = try PGN(parsing: twoChapterStudy.components(separatedBy: "\n\n[Event").first!)
    #expect(PGNImport.verdict(for: .white, in: study) == nil, "a study chapter has no result")
}
