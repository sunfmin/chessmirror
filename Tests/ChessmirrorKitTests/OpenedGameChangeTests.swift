@testable import ChessmirrorKit
import Foundation
import Testing
import ChessmirrorKitTesting

/// A game opened under way shows what its last move changed (chessmirror#105). Opening it asks
/// twice: `appear` retunes, which starts the badge's weighing, and the deck arriving retunes
/// again, which cancels that weighing and starts a second that joins the first one's search.
/// The search the first reader left must still answer the one that joined it.
@Suite("a game opened under way")
@MainActor
struct OpenedGameChangeTests {
    private func analysis(_ cp: Int, _ uci: String, _ san: String) -> Analysis {
        Analysis(depth: 20, lines: [Line(score: .centipawns(cp), uciMoves: [uci], san: [san])])
    }

    @Test("shows what the last move changed, every time it is opened")
    func showsWhatTheLastMoveChanged() async throws {
        let before = try #require(Game(startFEN: PGN.standardStartFEN))
        let game = try #require(Game(startFEN: PGN.standardStartFEN, uciMoves: ["g1f3"]))
        let openings = 1000
        var missing = 0
        for _ in 0..<openings {
            let engine = ScriptedEngine([], byPosition: [
                before.state.fen: analysis(30, "e2e4", "e4"),
                game.state.fen: analysis(-20, "d7d5", "d5"),
            ])
            let session = GameSession.fresh(game)
            session.appear(on: EngineHost(engine), library: nil)
            session.dealDeck()
            await session.settled()
            if session.moveChange == nil { missing += 1 }
            session.disappear()
        }
        #expect(missing == 0, "\(missing) of \(openings) openings showed no change for the last move")
    }
}
