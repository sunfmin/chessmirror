import ChessmirrorKit
import Foundation
import Testing

/// The one way a picture becomes a game, whichever door it came in through. The screens
/// switch on the outcome, so the outcome is what is checked: the cases and the routing
/// between them (docs/adr/0011).
struct BoardIntakeTests {
    @Test("a source that is not a picture is unreadable")
    func garbageIsUnreadable() async throws {
        let intake = await BoardIntake.read(.data(Data("not a picture".utf8)))
        guard case .unreadable = intake else {
            Issue.record("expected .unreadable")
            return
        }
        // The camera and the clipboard show `unreadableAlert` without an `Intake`; a file
        // that will not decode must say the same thing, and say it is the picture.
        let alert = try #require(intake.alert, "a failure has to become a message")
        #expect(alert == BoardIntake.Intake.unreadableAlert)
        #expect(alert.title == localized("intake.unreadable.title"))
        #expect(alert.message == localized("intake.unreadable.message"))
    }

    @Test("a picture without a board says so")
    func blankIsNoBoard() async throws {
        let blank = RGBImage(
            width: 480, height: 360,
            pixels: [UInt8](repeating: 245, count: 480 * 360 * 3)
        )
        let intake = await BoardIntake.read(.image(blank))
        guard case .noBoard = intake else {
            Issue.record("expected .noBoard")
            return
        }
        // Its own wording, not the unreadable one: the picture opened, the board is missing.
        let alert = try #require(intake.alert, "a failure has to become a message")
        #expect(alert.title == localized("intake.noBoard.title"))
        #expect(alert.message == localized("intake.noBoard.message"))
        #expect(alert != BoardIntake.Intake.unreadableAlert)
    }

    /// The camera has no other copy of what it shot, so what the read makes of it changes nothing.
    @MainActor
    @Test("a photograph is kept as it was decoded, though no board is found in it")
    func aPhotographIsKeptWhateverIsRead() async {
        let photograph = RGBImage(
            width: 48, height: 36,
            pixels: (0..<(48 * 36 * 3)).map { UInt8(240 + $0 % 7) }
        )
        var kept: [RGBImage] = []
        let intake = await BoardIntake.read(.image(photograph), keepingPhotograph: { kept.append($0) })
        guard case .noBoard = intake else {
            Issue.record("expected .noBoard")
            return
        }
        #expect(kept.map(\.pixels) == [photograph.pixels], "once, and the picture itself")
    }

    /// The routing 0011 hangs on: a legal reading is a game, never an editor.
    @Test("a legal reading opens as a game")
    func renderedBoardPlays() async throws {
        let image = try #require(BoardRenderer.image(fen: PGN.standardStartFEN))
        let intake = await BoardIntake.read(.image(image))
        guard case .played(let game, _, _, let picture) = intake else {
            Issue.record("expected .played")
            return
        }
        #expect(game.state.fen == PGN.standardStartFEN)
        #expect(picture.width > 0, "the board is cut out of the frame")
        #expect(intake.alert == nil, "a game opens; it shows no message")
    }

    /// The Files door hands over a URL rather than bytes, and the picture it names must be the
    /// one that is read.
    @Test("a picked file is decoded to the picture it holds")
    func aFileIsDecodedToItsPicture() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(BoardIntake.decode(.file(url)) == nil, "a file that is not there is no picture")

        let stripes = RGBImage(
            width: 4, height: 2,
            pixels: [UInt8](repeating: 0, count: 12) + [UInt8](repeating: 255, count: 12)
        )
        try #require(stripes.pngData).write(to: url)
        let decoded = try #require(BoardIntake.decode(.file(url)))
        #expect(decoded.width == 4)
        #expect(decoded.height == 2)
        #expect(decoded.pixels == stripes.pixels)
    }
}
