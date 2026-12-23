import ChessmirrorKit
import Foundation
import Synchronization
import Testing

/// The weights, found by path rather than copied into the test bundle: they are 94 MiB,
/// and duplicating them into every build product to run the tests is a poor trade.
enum Nets {
    static let directory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // ChessmirrorKitTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // ios
        .appendingPathComponent("Resources/Nets")

    /// The one sf_19 wants, by the name its source gives it.
    static let net = directory.appendingPathComponent(EngineService.netFileName)

    static var arePresent: Bool { FileManager.default.fileExists(atPath: net.path) }
}

/// One engine for the whole suite, because building a thread pool and a table per test
/// would dominate the run — and because there is only ever one in the app either. One
/// engine means one search, so these tests run in order rather than at once; a second
/// analysis would legitimately supersede the first and truncate its stream.
private let shared: EngineService? = {
    guard Nets.arePresent else { return nil }
    return try? EngineService(
        netURL: Nets.net,
        configuration: .init(threads: 2, hashMegabytes: 64, multiPV: 3)
    )
}()

/// Runs a task's steps one at a time on a queue, so a test can wait for the task to be suspended.
private final class OneQueue: TaskExecutor {
    private let queue = DispatchQueue(label: "EngineTests.OneQueue")

    func enqueue(_ job: consuming ExecutorJob) {
        let job = UnownedJob(job)
        queue.async { job.runSynchronously(on: self.asUnownedTaskExecutor()) }
    }

    /// Returns once every step queued before the call has run.
    func drained() async {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume() }
        }
    }
}

/// Serialized because the tests share one engine, and one engine is one search: a second
/// analysis legitimately supersedes the first and truncates its stream, so running these
/// at once would have them stealing each other's answers.
@Suite("Stockfish engine", .serialized)
struct EngineTests {
    private func engine() throws -> EngineService {
    try #require(shared, "the NNUE weights are missing — see ios/README.md")
}

    @Test("the engine starts once its weights are where it was told")
    func engineStarts() async throws {
        let service = try engine()
        let game = try #require(Game(startFEN: PGN.standardStartFEN))
        // Construction sets the options; a first search proves the whole path — create,
        // options, search, report.
        #expect(await service.evaluate(game, budget: .depth(2)) != nil)
    }

    @Test("a missing net is refused rather than taking the process with it")
    func aMissingNetIsRefused() async {
        // Stockfish answers a failed net load with exit(EXIT_FAILURE), which in an app means
        // the process simply vanishes. The bridge checks the files first; this is that check.
        let absent = Nets.directory.appendingPathComponent("nn-000000000000.nnue")
        #expect(throws: EngineService.StartupFailure.networkMissing) {
            _ = try EngineService(netURL: absent)
        }
    }

    @Test("a file too small to be a net is refused too")
    func aTruncatedNetIsRefused() async throws {
        let stub = FileManager.default.temporaryDirectory
            .appendingPathComponent("chessmirror-truncated.nnue")
        try Data(repeating: 0, count: 1024).write(to: stub)
        defer { try? FileManager.default.removeItem(at: stub) }

        #expect(throws: EngineService.StartupFailure.networkTooSmall) {
            _ = try EngineService(netURL: stub)
        }
    }

    @Test("an analysis deepens, and every line it reports is playable")
    func analysisDeepens() async throws {
        let service = try engine()
        let game = try #require(Game(startFEN: PGN.standardStartFEN))

        var snapshots: [Analysis] = []
        for await analysis in service.analyse(game, budget: .depth(10)) {
            snapshots.append(analysis)
        }

        #expect(snapshots.count > 1, "one snapshot per Depth was expected, got \(snapshots.count)")
        #expect(snapshots.map(\.depth) == snapshots.map(\.depth).sorted())
        #expect(snapshots.last?.depth == 10)

        let final = try #require(snapshots.last)
        #expect(final.lines.count == 3, "MultiPV was 3, got \(final.lines.count)")
        #expect(final.nodes > 0)
        for line in final.lines {
            let move = try #require(line.bestMove)
            #expect(game.state.move(matching: move) != nil, "\(move) is not legal here")
            #expect(!line.san.isEmpty)
        }
        // The opening is roughly level, and no reasonable search says otherwise.
        if case .centipawns(let value) = final.best?.score {
            #expect(abs(value) < 100, "the start position scored \(value)")
        } else {
            Issue.record("the start position should not be a mate score")
        }
    }

    @Test("rules are asked of a game while the engine searches another, and both answer right")
    func rulesQueriesRunBesideASearch() async throws {
        let service = try engine()
        let searched = try #require(Game(startFEN: "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1"))
        let asked = try #require(Game(startFEN: PGN.standardStartFEN))
        async let score = service.evaluate(searched, budget: .depth(12))
        for _ in 0..<200 {
            var game = asked
            let played = game.apply(uci: "e2e4")
            #expect(played)
            #expect(game.state.legalMoves.count == 20)
        }
        #expect(await score == .mate(in: 1), "the back rank mate, whatever was asked meanwhile")
    }

    @Test("a mate is found and named as a mate")
    func mateIsFound() async throws {
        let service = try engine()
        // Back-rank mate in one: Ra8#.
        let game = try #require(Game(startFEN: "6k1/5ppp/8/8/8/8/8/R3K2R w - - 0 1"))

        var last: Analysis?
        for await analysis in service.analyse(game, budget: .depth(8)) { last = analysis }
        let best = try #require(last?.best)
        #expect(best.score == .mate(in: 1))
        #expect(best.san.first == "Ra8#")
    }

    @Test("scores are White-relative whichever side is to move")
    func scoresAreWhiteRelative() async throws {
        let service = try engine()
        // White is a queen up. The sign must not depend on whose turn it is.
        let whiteToMove = try #require(Game(startFEN: "4k3/8/8/8/8/8/8/3QK3 w - - 0 1"))
        let blackToMove = try #require(Game(startFEN: "4k3/8/8/8/8/8/8/3QK3 b - - 0 1"))

        var white: Analysis?
        for await analysis in service.analyse(whiteToMove, budget: .depth(8)) { white = analysis }
        var black: Analysis?
        for await analysis in service.analyse(blackToMove, budget: .depth(8)) { black = analysis }

        for (label, analysis) in [("white to move", white), ("black to move", black)] {
            let score = try #require(analysis?.best?.score)
            switch score {
            case .centipawns(let value):
                #expect(value > 200, "\(label) scored \(value); White is a queen up")
            case .mate(let moves):
                #expect(moves > 0, "\(label) scored #\(moves); White is the one mating")
            }
        }
    }

    @Test("a time budget produces a legal move and honours the clock")
    func aTimeBudgetHonoursTheClock() async throws {
        let service = try engine()
        let game = try #require(Game(startFEN: PGN.standardStartFEN, uciMoves: ["e2e4", "e7e5"]))

        let started = ContinuousClock.now
        var last: Analysis?
        for await analysis in service.analyse(game, budget: .time(.milliseconds(400))) {
            last = analysis
        }
        let elapsed = ContinuousClock.now - started

        let uci = try #require(last?.bestMove)
        #expect(game.state.move(matching: uci) != nil)
        if MeasuredBounds.bind {
            #expect(elapsed < .seconds(4), "took \(elapsed) for a 400 ms budget")
        }
    }

    @Test("an unbounded analysis stops when it is asked to")
    func unboundedAnalysisStops() async throws {
        let service = try engine()
        let game = try #require(Game(startFEN: PGN.standardStartFEN))

        var seen = 0
        for await _ in service.analyse(game, budget: .untilStopped) {
            seen += 1
            // Ending the loop terminates the stream, which stops the engine — the same path a
            // screen being dismissed takes.
            if seen >= 3 { break }
        }
        #expect(seen == 3)

        // And the engine is usable straight afterwards, rather than wedged.
        var after = 0
        for await _ in service.analyse(game, budget: .depth(4)) { after += 1 }
        #expect(after > 0)
    }

    // ------------------------------------------------- the app coming and going
    //
    // What remains here is the half of the pause gate that no pure value can answer: what
    // pause and resume actually do to a live search. What a paused engine *decides* moved
    // to the seams — `SearchGate` answers budgets, and the depth grouper turns frames into
    // Analysis — where a test cannot hang, because there is no search to wait on.
    //
    // Every test here resumes in a `defer`: the suite shares one engine, so an engine left
    // paused by a failing test would hang every test after it rather than fail its own.

    /// Runs `work` and gives up after `limit`, `nil` meaning it did not finish in time.
    ///
    /// The test below turns on an unbounded search *ending*, and the way it regresses is that it
    /// does not: the stream never finishes and the test hangs. A hung suite is a much worse
    /// report than a failed expectation, so the deadline is what turns one into the other.
    private func within<T: Sendable>(
        _ limit: Duration, _ work: @escaping @Sendable () async -> T
    ) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask { await work() }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            let first = await group.next() ?? nil
            // Cancelling the loser terminates its stream, which stops the engine — so a search
            // that outran the deadline does not carry on into the next test.
            group.cancelAll()
            return first
        }
    }

    @Test("pausing stops the search already running")
    func pausingStopsTheRunningSearch() async throws {
        let service = try engine()
        defer { service.resume() }
        let game = try #require(Game(startFEN: PGN.standardStartFEN))

        // The loop never breaks out. The app going away is the only thing that can end this
        // stream, so this passes only if the pause is what ended it.
        let seen = try #require(
            await within(.seconds(5)) {
                var count = 0
                for await _ in service.analyse(game, budget: .untilStopped) {
                    count += 1
                    if count == 2 { service.pause() }
                }
                return count
            },
            "pausing did not stop the search that was running"
        )
        #expect(seen >= 2)
    }

    @Test("a paused engine ends a standing Analysis at once, and the next search still runs")
    func aStandingAnalysisIsRefusedWhilePaused() async throws {
        let service = try engine()
        defer { service.resume() }
        let game = try #require(Game(startFEN: PGN.standardStartFEN))

        service.pause()
        // The stream has to end by itself: a refusal that left it open would hang the screen
        // waiting for a snapshot that never comes.
        let seen = try #require(
            await within(.seconds(5)) {
                var count = 0
                for await _ in service.analyse(game, budget: .untilStopped) { count += 1 }
                return count
            },
            "a refused Analysis left its stream open"
        )
        #expect(seen == 0)

        // And the refusal let go of the engine: a background search, which queues behind a
        // running one, is not left waiting behind a search that never started.
        service.resume()
        let after = try #require(
            await within(.seconds(5)) { await service.analyseInBackground(game, depth: 4) },
            "the refused search still held the engine"
        )
        #expect(after?.depth == 4)
    }

    @Test("a bounded search waits for the app rather than coming back empty")
    func aBoundedSearchHoldsWhilePaused() async throws {
        let service = try engine()
        defer { service.resume() }
        let game = try #require(Game(startFEN: PGN.standardStartFEN))

        let answered = Atomic<Bool>(false)
        service.pause()
        let search = Task {
            let score = await service.evaluate(game, budget: .depth(6))
            answered.store(true, ordering: .releasing)
            return score
        }

        // Depth 6 from the start position takes a few milliseconds, so this is long enough for
        // an engine that ignored the gate to have finished and given itself away.
        try await Task.sleep(for: .milliseconds(400))
        // Read out before asserting: `Atomic` is non-copyable, and `#expect` needs to be handed
        // something it can capture.
        let answeredWhilePaused = answered.load(ordering: .acquiring)
        #expect(!answeredWhilePaused, "a paused engine answered a bounded search")

        service.resume()
        #expect(await search.value != nil, "a held search should run on the way back, not fail")
    }

    /// The caller here is an import's Review: called off while the app is away, it must not stay
    /// parked behind the pause until the app comes back.
    @Test("a background search held by the pause ends when its caller is cancelled")
    func aHeldSearchEndsWhenCancelled() async throws {
        let service = try engine()
        defer { service.resume() }
        let game = try #require(Game(startFEN: PGN.standardStartFEN))

        let ended = Atomic<Bool>(false)
        // The task runs on a serial queue of its own, so whatever is queued after it runs once
        // the task has gone as far as it can: parked, not merely started.
        let steps = OneQueue()
        service.pause()
        let held = Task(executorPreference: steps) {
            let found = await service.analyseInBackground(game, depth: 4)
            ended.store(true, ordering: .releasing)
            return found
        }
        await steps.drained()
        let endedWhileHeld = ended.load(ordering: .acquiring)
        #expect(!endedWhileHeld, "a paused engine let a background search through")

        held.cancel()
        await until { ended.load(ordering: .acquiring) }
        let endedByCancelling = ended.load(ordering: .acquiring)
        // Required, not expected: a search the cancel did not release may never end, and awaiting
        // its value below would hang the run instead of failing it.
        try #require(endedByCancelling, "cancelling left the search parked behind the pause")
        #expect(await held.value == nil)
    }
}

/// The bound itself, on the real engine: at 1400 Stockfish picks among its top moves rather than
/// playing the best one, and says which only in `bestmove` (docs/adr/0038).
///
/// A convergence property rather than an exact move, as ADR 0009 asks of every test of the real
/// engine: the pick is a seeded random, so one position may well get the best move — but six
/// positions all getting it is what a bound that never took would look like.
/// In the same serialized suite as the rest, for the same reason: one engine is one search, and a
/// bound search superseded by another suite's would answer with nothing.
extension EngineTests {
    @Test("a bound engine chooses like a weaker player, and the next search is unbound")
    func aBoundEngineErrs() async throws {
        let service = try engine()
        let openings = [
            ["e2e4", "e7e5", "g1f3", "b8c6"], ["d2d4", "d7d5", "c2c4"],
            ["e2e4", "c7c5", "g1f3", "d7d6"], ["e2e4", "e7e6", "d2d4", "d7d5"],
            ["c2c4", "e7e5"], ["g1f3", "d7d5", "g2g3"],
        ]
        var differed = 0
        for moves in openings {
            let game = try #require(Game(startFEN: PGN.standardStartFEN, uciMoves: moves))
            var full: Analysis?
            for await snapshot in service.analyse(game, budget: .depth(10), lines: 1) { full = snapshot }
            var bound: Analysis?
            for await snapshot in service.analyse(
                game, budget: .depth(10), lines: 1, strength: .elo(1400)
            ) { bound = snapshot }
            let chosen = try #require(bound?.bestMove, "a bound search still answers")
            #expect(game.state.move(matching: chosen) != nil, "with a legal move")
            #expect(bound?.best?.uciMoves.first == chosen, "and the chosen move heads the lines")
            if chosen != full?.bestMove { differed += 1 }
        }
        #expect(differed > 0, "six positions and never a weaker pick is a bound that did not take")

        // The bound is cleared for whatever searches next: the same position at 满力 answers with
        // its strongest line first, which a bound search only does by chance.
        let game = try #require(Game(startFEN: PGN.standardStartFEN, uciMoves: openings[0]))
        var again: Analysis?
        for await snapshot in service.analyse(game, budget: .depth(10), lines: 1) { again = snapshot }
        #expect(again?.bestMove != nil)
        #expect(again?.lines.count == 1, "one line asked for, one line reported: no skill MultiPV")
    }
}
