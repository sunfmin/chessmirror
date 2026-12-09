import AVFoundation
import ChessmirrorKit
import ChessmirrorKitTesting
import SwiftUI
import Testing

@testable import Chessmirror

/// The camera with no camera behind it: the Simulator, or a phone where the discovery session
/// found none. Attaching the preview must leave the screen standing rather than
/// reach for a device that is not there.
@MainActor
@Suite
struct BoardCameraWithoutDevice {
    @Test func attachingThePreviewWithNoDeviceDoesNotCrash() {
        #expect(AVCaptureDevice.default(for: .video) == nil, "this test is for a host with no camera")
        let camera = BoardCamera()
        let preview = AVCaptureVideoPreviewLayer(session: camera.session)
        camera.attach(preview: preview)
        #expect(preview.session === camera.session)
    }
}

/// 拍棋盘, photographed with a picture standing in for the camera's feed.
@MainActor
@Suite(.serialized, .drawing(in: .chinese))
struct BoardCameraScreenshots {
    /// A phone with two lenses and a board in front of them: a picture under the preview's own
    /// layers. Sendable as the camera is, and what it adds is one image that never changes.
    nonisolated private final class PicturedCamera: BoardCamera, @unchecked Sendable {
        let feed: CGImage

        init(feed: CGImage) { self.feed = feed }

        override func authorised() async -> Bool { true }
        override func start(lens: Lens) async -> Ready { Ready(running: true, macro: true) }
        override func attach(preview: AVCaptureVideoPreviewLayer) {
            let picture = CALayer()
            picture.contents = feed
            picture.contentsGravity = .resizeAspectFill
            picture.frame = CGRect(x: 0, y: 0, width: feed.width, height: feed.height)
            preview.insertSublayer(picture, at: 0)
        }
    }

    /// A board on a table, seen from a little to one side, the size of the screen it fills.
    private func table(_ size: CGSize) throws -> CGImage {
        let game = try #require(Game(
            startFEN: PGN.standardStartFEN, uciMoves: ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5"]
        ))
        let draft = try #require(PositionDraft(fen: game.state.fen))
        let renderer = ImageRenderer(content:
            BoardView(pieces: draft.pieces)
                .frame(width: size.width * 0.8, height: size.width * 0.8)
                .rotation3DEffect(.degrees(24), axis: (x: 1, y: 0.15, z: 0.1))
                .frame(width: size.width, height: size.height)
                .background(Color(red: 0.32, green: 0.36, blue: 0.38))
        )
        renderer.scale = 1
        return try #require(renderer.cgImage)
    }

    @Test("the viewfinder shows the board, the two lenses and a shutter that is ready")
    func aiming() async throws {
        let screen = try #require(UIApplication.shared.connectedScenes.lazy
            .compactMap { $0 as? UIWindowScene }.first).screen.bounds.size
        let camera = PicturedCamera(feed: try table(screen))
        let rendered = await ScreenImage.write("camera", "aiming", until: { $0.contains("微距") }) {
            BoardCameraScreen(camera: camera) { _ in }
        }
        #expect(rendered.says("标准"))
        #expect(!rendered.says(localized("camera.missing")))
        #expect(!rendered.says(localized("camera.denied")))
        // The feed is on the screen: the middle of it is board, not the black behind the preview.
        let pixels = try #require(ScreenImage.Pixels(of: rendered.url))
        let middle = (0..<pixels.width).filter {
            let colour = pixels.colour(x: $0, y: pixels.height / 2)
            return colour.r > 176 && colour.b < 192 && colour.r - colour.b > 50
        }
        #expect(middle.count > pixels.width / 3, "only \(middle.count) of \(pixels.width) pixels are board")
    }
}
