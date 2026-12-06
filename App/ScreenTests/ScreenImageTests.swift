import SwiftUI
import Testing
import UIKit

/// The harness held to what makes it worth trusting: a screen it cannot hear fails, and the words
/// it hands back say where they were drawn.
@MainActor
@Suite(.serialized)
struct ScreenImageTests {
    /// With nothing listening SwiftUI builds no accessibility tree, and a harness that handed back
    /// that silence would pass every `#expect(!rendered.says(…))` in the suite. A tree SwiftUI has
    /// already built outlives the switch going off (measured: the words still came back), so the
    /// harness holds a screen to the switch itself, and to its words.
    @Test("a screen drawn with the accessibility switch off fails rather than passes")
    func switchedOffFails() async {
        #expect(ScreenImage.listen(), "the switch exists on this runtime")
        #expect(ScreenImage.isListening)
        ScreenImage.listen(false)
        defer { ScreenImage.listen(true) }
        #expect(!ScreenImage.isListening, "and it can be put off")

        await withKnownIssue("the harness hears nothing and says so") {
            _ = await ScreenImage.write("harness-switched-off", size: CGSize(width: 300, height: 200)) {
                Text("Something to say")
            }
        } matching: { issue in
            // In a process that has not drawn a screen yet, the tree is never built and the words
            // are gone too (measured, running this suite alone): both are the harness failing.
            issue.comments.contains { $0.rawValue.contains("switch is off") || $0.rawValue.contains("said nothing") }
        }
    }

    @Test("a screen that says nothing fails rather than passes")
    func silenceFails() async {
        await withKnownIssue("an empty screen is a failure, not a pass") {
            _ = await ScreenImage.write("harness-silent", size: CGSize(width: 300, height: 200)) {
                Color.clear
            }
        } matching: { issue in
            issue.comments.contains { $0.rawValue.contains("said nothing") }
        }
    }

    @Test("a screen that never settles fails, saying what it last said")
    func neverSettlingFails() async {
        await withKnownIssue("the wait is bounded") {
            _ = await ScreenImage.write("harness-unsettled", size: CGSize(width: 300, height: 200), interact: { _ in
                await ScreenImage.settle(until: { $0.contains("never") })
            }) {
                Text("always")
            }
        } matching: { issue in
            issue.comments.contains { $0.rawValue.contains("did not settle") && $0.rawValue.contains("always") }
        }
    }

    /// A button of a known size in a known place comes back there, in the window's own points.
    @Test("each word comes back with its frame in window points")
    func framesAreInWindowPoints() async throws {
        let size = CGSize(width: 300, height: 400)
        let rendered = await ScreenImage.write("harness-frames", size: size) {
            VStack(spacing: 0) {
                Spacer().frame(height: 100)
                Button {} label: { Text("Press").frame(width: 120, height: 50) }
                Spacer()
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .ignoresSafeArea()
        }
        let frame = try #require(rendered.frames(of: "Press").first)
        #expect(abs(frame.midX - 150) < 1 && abs(frame.minY - 100) < 1, "\(frame)")
        #expect(frame.width >= 44 && frame.height >= 44, "a control is at least 44×44 pt")
        #expect(rendered.bounds == CGRect(origin: .zero, size: size))
        #expect(rendered.safeArea.contains(frame))
    }

    /// A list row whose content is one control is pressed anywhere on the row — real taps opened an
    /// About picker's menu over 49 pt of its 52 pt row while it reported 34 pt —
    /// so it is held to its row. A small button beside a row's text is pressed only where it is.
    @Test("a control that is its list row's content is held to the row, and nothing else is")
    func rowContentIsHeldToItsRow() async throws {
        let rendered = await ScreenImage.write("harness-list-row", size: CGSize(width: 390, height: 400)) {
            List {
                Picker("Pick", selection: .constant(1)) {
                    Text("One").tag(1)
                    Text("Two").tag(2)
                }
                HStack {
                    Text("Words")
                    Spacer()
                    Button("Go") {}.buttonStyle(.borderless).font(.caption2)
                }
            }
        }
        let breaches = rendered.layoutBreaches().filter { $0.rule == .smallControl }
        let picker = try #require(rendered.elements.first { $0.text.hasPrefix("Pick") && $0.isControl },
                                 "\(rendered.elements.map { "\($0.text) \($0.traits.rawValue) \($0.frame)" })")
        let row = try #require(picker.row, "the picker is its row's content: \(picker.frame)")
        #expect(row.height >= 44 && row.contains(picker.frame), "\(row) holds \(picker.frame)")
        #expect(!breaches.contains { $0.word.text.hasPrefix("Pick") }, "\(breaches)")
        let go = try #require(rendered.elements.first { $0.text == "Go" })
        #expect(go.row == nil, "a button beside a row's text is not the row: \(go.frame)")
        #expect(go.frame.height >= 44 || breaches.contains { $0.word.text == "Go" },
                "and a small one is still a breach: \(breaches)")
    }

    /// lightbox groups the pictures by what the manifest says each shows, and the manifest says
    /// it from the picture's name and how it was drawn: the screen a name's first word (or a
    /// screen of more than one), its state the rest, the variants the drawing's own.
    @Test("a picture's name and drawing are its manifest entry")
    func pictureEntry() async throws {
        let plain = ScreenImage.Picture(name: "library-auto-fetch-failed", style: .light, size: CGSize(width: 402, height: 874))
        #expect(plain.path == "library-auto-fetch-failed.png")
        #expect(plain.screen == "library")
        #expect(plain.state == "auto-fetch-failed")
        #expect(plain.variants == ["appearance": "light", "size": "402x874"])

        let long = ScreenImage.Picture(name: "no-slips-toggle-off", style: .dark, size: CGSize(width: 320, height: 568))
        #expect(long.screen == "no-slips")
        #expect(long.state == "toggle-off")
        #expect(long.variants == ["appearance": "dark", "size": "320x568"])

        #expect(ScreenImage.Picture(name: "unfolded", style: .light, size: .zero).state == "default")

        let drawn = await ScreenImage.write("harness-manifest", size: CGSize(width: 300, height: 200)) {
            Text("Kept")
        }
        let manifest = try JSONDecoder().decode(
            ScreenImage.Manifest.self, from: Data(contentsOf: ScreenImage.Manifest.file))
        #expect(manifest.kind == "lightbox.manifest")
        #expect(manifest.images[drawn.url.lastPathComponent]
                == .init(screen: "harness", state: "manifest", variants: ["appearance": "light", "size": "300x200"]))
    }
}
