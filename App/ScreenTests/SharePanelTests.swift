import ChessmirrorKit
import ChessmirrorKitTesting
import SwiftUI
import Testing

@testable import Chessmirror

/// 棋镜 in another app's share sheet, photographed: the panel the extension shows, without the
/// extension around it.
@MainActor
@Suite(.serialized, .drawing(in: .chinese))
struct SharePanelScreenshots {
    @Test("a picture that was kept is said to be, with the way to go and look at it")
    func kept() async throws {
        let arrival = Arrival()
        var opened = false
        let rendered = await ScreenImage.write("share", "kept", interact: { window in
            #expect(ScreenImage.words(in: window).contains(localized("share.reading")))
            arrival.state = .kept
            await ScreenImage.settle()
            #expect(ScreenImage.activate(localized("share.open"), in: window))
        }) {
            SharePanel(arrival: arrival, open: { opened = true }, close: {})
        }
        #expect(rendered.says("收到了"))
        #expect(rendered.says("打开棋镜就能看这个局面"))
        #expect(rendered.says(localized("done")), "and the way back to the app it was shared from")
        #expect(!rendered.says(localized("share.reading")))
        #expect(opened)
    }
}
