import ChessmirrorKit
import Darwin
import SwiftUI
import Testing
import UIKit

@testable import Chessmirror

/// Draws a screen the way the app draws it, writes the picture, and hands back what the screen
/// says.
///
/// This is the glue and nothing else: a window on the simulator's own screen, the real view in it,
/// long enough for it to settle, one picture. Everything a screenshot needs to vary — the game,
/// the engine, which way up the board is — a test varies for itself and passes in, so the next
/// screenshot is a new `subject` and no new plumbing.
///
/// The words come back with the picture on purpose. A PNG is for a person to look at once; the
/// list of everything the screen said is what a test can hold the screen to for ever after.
@MainActor
enum ScreenImage {
    /// Where the pictures land: `ios/App/out`, beside the source rather than deep inside
    /// DerivedData, because the whole point of them is that someone opens them.
    static let directory = URL(filePath: #filePath)
        .deletingLastPathComponent()  // ScreenTests
        .deletingLastPathComponent()  // App
        .appending(path: "out", directoryHint: .isDirectory)

    /// One word on screen and where it was drawn, in the window's own points.
    struct Word: Equatable {
        let text: String
        let frame: CGRect
        /// What kind of thing VoiceOver says it is: a button, an adjustable, static text.
        var traits: UIAccessibilityTraits = []
        /// The part of it a scroll view lets be seen: the frame cut to what each scroll view it is
        /// in shows, along the way that one scrolls. Empty for something scrolled out of sight.
        var shown: CGRect? = nil
        /// The class that said it, so the system's own chrome can be told from the app's.
        var kind: String = ""
        /// Where a finger lands on it, when that is not its frame: a navigation bar's item, whose
        /// hit region UIKit widens past the frame it reports (Cancel reports 78×36 and hit-tests over
        /// its 86×44 glass platter). Nil for everything else.
        var reach: CGRect? = nil
        /// The list row it is the whole content of, when it is: a row whose content is one control
        /// is that control, and a finger pressing anywhere on the row presses it. Its frame is
        /// only the content inside the row's margins — an About picker reports 34 pt in a 52 pt
        /// row, and real taps open its menu over 49 pt of that row.
        var row: CGRect? = nil

        /// Where a finger presses it: its reach in a bar, its row in a list, else its own frame.
        var pressed: CGRect { reach ?? row ?? frame }

        /// Something a finger presses, which is held to the 44×44 pt a finger needs.
        var isControl: Bool {
            !traits.intersection([.button, .link, .adjustable, .keyboardKey]).isEmpty
        }
    }

    /// One rendered screen: the file it was written to, and every word it drew and where.
    struct Rendered {
        let url: URL
        /// The accessibility tree, flattened. It is the only account SwiftUI will give of the text
        /// it drew — and it is the same account VoiceOver reads out, so a screen that says nothing
        /// here is a screen that says nothing to anybody.
        let elements: [Word]
        /// The window the screen was drawn in, and the part of it the safe areas leave.
        let bounds: CGRect
        let safeArea: CGRect

        var words: [String] { elements.map(\.text) }
        func says(_ text: String) -> Bool { words.contains { $0.contains(text) } }
        func count(of text: String) -> Int { words.count { $0.contains(text) } }
        /// Where each word containing `text` was drawn, so a test can hold the layout to something.
        func frames(of text: String) -> [CGRect] {
            elements.filter { $0.text.contains(text) }.map(\.frame)
        }

        /// One way a screen breaks the layout rules every screen keeps.
        struct Breach: CustomStringConvertible {
            enum Rule: Equatable { case outsideSafeArea, overlap, smallControl }
            let rule: Rule
            /// The element that breaks it, with `frame` the whole of it and `shown` what is seen.
            let word: Word
            let description: String
        }

        /// Every way this screen breaks the layout rules every screen keeps: everything labelled
        /// inside the safe area, no two labelled things on top of each other, and every control at
        /// least 44×44 pt.
        func layoutBreaches() -> [Breach] {
            // A label and a value of one element come back as two words with one frame.
            var merged: [Word] = []
            for word in elements where !word.frame.isEmpty {
                if let at = merged.firstIndex(where: { $0.frame == word.frame }) {
                    let both = merged[at]
                    merged[at] = Word(text: both.text + " / " + word.text, frame: both.frame,
                                      traits: both.traits.union(word.traits), shown: both.shown, kind: both.kind)
                } else {
                    merged.append(word)
                }
            }
            // What is on screen, as much of it as is: not what is scrolled out of sight, and not
            // the system's own scroll indicators, which are drawn over content by design.
            func seen(_ word: Word) -> CGRect { word.shown ?? word.frame }
            let visible = merged.filter { word in
                let part = seen(word)
                return !word.kind.contains("ScrollIndicator") && !part.isNull && part.width > 0.5 && part.height > 0.5
            }
            // A container holds what it labels, which is not the two of them on top of each other:
            // the toolbar around its buttons, a picker's row around its value.
            func holds(_ outer: Word, _ inner: Word) -> Bool {
                seen(outer) != seen(inner) && seen(outer).insetBy(dx: -0.5, dy: -0.5).contains(seen(inner))
            }
            let shown = visible.filter { word in !visible.contains { holds(word, $0) } }
            func describe(_ word: Word) -> String {
                let f = word.frame
                return "「\(word.text)」 at (\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))×\(Int(f.height)))"
            }
            var breaches: [Breach] = []
            let inside = safeArea.insetBy(dx: -0.5, dy: -0.5)
            for word in shown where !inside.contains(seen(word)) {
                breaches.append(Breach(rule: .outsideSafeArea, word: word,
                                       description: "\(describe(word)) is outside the safe area \(safeArea)"))
            }
            for (i, a) in shown.enumerated() {
                for b in shown[(i + 1)...] {
                    let both = seen(a).intersection(seen(b))
                    if !both.isNull, both.width > 0.5, both.height > 0.5 {
                        breaches.append(Breach(rule: .overlap, word: a,
                                               description: "\(describe(a)) overlaps \(describe(b))"))
                    }
                }
            }
            // Its whole frame, not the part a scroll view shows: scrolled into view, that is its size.
            // Every control, containers too: a picker's row holding its value is still pressed.
            for word in visible where word.isControl && (word.pressed.width < 43.5 || word.pressed.height < 43.5) {
                breaches.append(Breach(rule: .smallControl, word: word,
                                       description: "\(describe(word)) is a control smaller than 44×44 pt"
                                           + (word.pressed == word.frame ? ""
                                              : ", pressed over \(Int(word.pressed.width))×\(Int(word.pressed.height))")))
            }
            return breaches
        }
    }

    /// How long a screen may take to stop changing before the test says it never did.
    static let settleLimit: Duration = .seconds(2)

    /// - Parameters:
    ///   - screen: the place in the app the picture shows, and `state` what that place shows: the
    ///     names lightbox's manifest and lightbox.flows.json know it by. How it was drawn is in
    ///     neither: the language is the one spoken (`.drawing(in:)`), the rest is given below.
    ///   - file: the picture's name on disk when it is not `<screen>-<state>`, which only one
    ///     variant of a state can be. lightbox knows a picture's history by it, so it stays when
    ///     the names change.
    ///   - size: the screen to draw on, when it is not the phone the suite is running on. A window
    ///     of a stated size has no scene and so no safe areas — which is exactly an iPhone with a
    ///     Home button, and is how a screen gets photographed at a size this run does not have.
    ///   - text: the text size it is drawn at.
    ///   - condition: what the screen has to say before it is taken, for a screen that is told
    ///     something after it appears (a scripted engine's snapshot). Quiet is not the same as
    ///     told: under load the screen can sit still on 正在计算 for longer than two harvests
    ///     before the snapshot reaches it (a fast gate of 2026-12-03, tests at 138s against 93s).
    static func write(
        _ screen: String,
        _ state: String,
        file: String? = nil,
        style: UIUserInterfaceStyle = .light,
        size: CGSize? = nil,
        text: DynamicTypeSize = .large,
        until condition: ([String]) -> Bool = { _ in true },
        interact: ((UIWindow) async -> Void)? = nil,
        sourceLocation: SourceLocation = #_sourceLocation,
        of subject: () -> some View
    ) async -> Rendered {
        if !listen() {
            Issue.record(
                "_AXSSetAutomationEnabled is not in libAccessibility: nothing builds the accessibility tree, so no screen can say anything",
                sourceLocation: sourceLocation)
        } else if !isListening {
            // SwiftUI keeps a tree it has built after the switch goes off, so the words alone
            // would not show this; the switch itself is what a screen drawn now is heard by.
            Issue.record(
                "the accessibility switch is off: what this screen says cannot be trusted to be heard",
                sourceLocation: sourceLocation)
        }
        // Nothing moves: a picture is of where things end up, and a screen is settled when its
        // words stop changing, which an animation in flight would only put off.
        let animating = UIView.areAnimationsEnabled
        UIView.setAnimationsEnabled(false)
        defer { UIView.setAnimationsEnabled(animating) }
        let window = newWindow(style: style, size: size)
        let controller = UIHostingController(
            rootView: subject().dynamicTypeSize(text).transaction {
                $0.disablesAnimations = true
                $0.animation = nil
            })
        controller.overrideUserInterfaceStyle = style
        // Clear rather than the hosting controller's default white, which would otherwise show
        // through the safe areas and light up the edges of a dark screen.
        controller.view.backgroundColor = .clear
        window.rootViewController = controller
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        await $drawing.withValue(window) {
            await settle(until: condition, sourceLocation: sourceLocation)
            if let interact {
                await interact(window)
                await settle(sourceLocation: sourceLocation)
            }
            await holdStill(sourceLocation: sourceLocation)
        }

        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { context in
            if !window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) {
                window.layer.render(in: context.cgContext)
            }
        }
        let name = file ?? "\(screen)-\(state)"
        let url = directory.appending(path: "\(name).png")
        try? FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true
        )
        try? image.pngData()?.write(to: url, options: .atomic)
        keep(
            .init(
                screen: screen, state: state,
                variants: variants(style: style, size: window.bounds.size, text: text)),
            of: url.lastPathComponent)

        let rendered = Rendered(
            url: url, elements: elements(in: window), bounds: window.bounds,
            safeArea: window.bounds.inset(by: window.safeAreaInsets))
        // A screen that says nothing is a harness that heard nothing, and it would pass every
        // `#expect(!rendered.says(…))` there is.
        if rendered.elements.isEmpty {
            Issue.record(
                "\(name) said nothing: no accessibility element on screen, so nothing about it can be checked",
                sourceLocation: sourceLocation)
        }
        // The window is done with, and a key window left standing would still be the key one when
        // the next screenshot puts its own on screen.
        window.isHidden = true
        return rendered
    }

    // ----------------------------------------------------------------- the manifest

    /// How a picture was drawn, as lightbox's manifest says it: the language spoken while it was,
    /// and the appearance, size in points and text size it was given, each named as agent-xcode's
    /// harness names them (`agent-xcode help render`).
    static func variants(
        style: UIUserInterfaceStyle, size: CGSize, text: DynamicTypeSize
    ) -> [String: String] {
        let steps = ["xs", "s", "m", "l", "xl", "xxl", "xxxl", "ax1", "ax2", "ax3", "ax4", "ax5"]
        return [
            "language": Speech.language.rawValue,
            "appearance": style == .dark ? "dark" : "light",
            "size": "\(Int(size.width))x\(Int(size.height))",
            "text": zip(DynamicTypeSize.allCases, steps).first { $0.0 == text }?.1 ?? "\(text)",
        ]
    }

    /// lightbox's manifest of the pictures in `directory`, `lightbox.json`, which
    /// scripts/screen-tests.sh hands to `lightbox add` with them so the batch's page groups them
    /// by screen and state.
    struct Manifest: Codable, Equatable {
        /// What one picture shows (`lightbox add --help`).
        struct Entry: Codable, Equatable {
            let screen: String
            let state: String
            let variants: [String: String]
        }
        var kind = "lightbox.manifest"
        var version = 1
        var images: [String: Entry] = [:]

        static let file = directory.appending(path: "lightbox.json")
    }

    /// Puts the picture at `path` in the manifest, read again each time and merged into, so a
    /// narrowed run keeps the entries of the pictures it did not draw.
    private static func keep(_ entry: Manifest.Entry, of path: String) {
        let file = Manifest.file
        var manifest = (try? Data(contentsOf: file))
            .flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) } ?? Manifest()
        manifest.images[path] = entry
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try? encoder.encode(manifest).write(to: file, options: .atomic)
    }

    // ----------------------------------------------------------------- plumbing

    /// Puts something on the other end of the accessibility tree, or takes it away.
    ///
    /// SwiftUI does not build that tree unless somebody is listening: with no VoiceOver there are
    /// no elements, and a screenshot test that asks what the screen says gets silence. This is the
    /// switch the UI-testing runner throws before it reads a screen, and it is only reachable by
    /// hand — which is fair enough for a lever no shipping app has any business pulling.
    ///
    /// The first screen switches it on; after that it stays as it was last put, so a test can
    /// switch it off and see the harness fail. Answers whether the switch exists at all: it is a
    /// private symbol, and any iOS release may take it away.
    @discardableResult
    static func listen(_ on: Bool? = nil) -> Bool {
        guard let automation else { return false }
        if let on {
            automation(on)
            switchedOn = on
        } else if switchedOn == nil {
            automation(true)
            switchedOn = true
        }
        return true
    }

    private static var switchedOn: Bool?

    /// Whether the switch is on now, as libAccessibility itself answers; as it was last put, on a
    /// runtime without the getter.
    static var isListening: Bool {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
            let symbol = dlsym(library, "_AXSAutomationEnabled")
        else { return switchedOn == true }
        return unsafeBitCast(symbol, to: (@convention(c) () -> Bool).self)()
    }

    private static let automation: (@convention(c) (Bool) -> Void)? = {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
            let symbol = dlsym(library, "_AXSSetAutomationEnabled")
        else { return nil }
        return unsafeBitCast(symbol, to: (@convention(c) (Bool) -> Void).self)
    }()

    /// A window the size of the device the test is running on, on the host app's own scene so
    /// that the safe areas are a real phone's rather than nothing at all.
    private static func newWindow(style: UIUserInterfaceStyle, size: CGSize?) -> UIWindow {
        let scene = UIApplication.shared.connectedScenes.lazy
            .compactMap { $0 as? UIWindowScene }
            .first
        let window =
            scene.map { UIWindow(windowScene: $0) }
            ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        if let size { window.frame = CGRect(origin: .zero, size: size) }
        window.overrideUserInterfaceStyle = style
        return window
    }

    /// The window being drawn, for a `settle()` called from inside an `interact`.
    @TaskLocal private static var drawing: UIWindow?

    /// Until the screen has been told everything it is going to be told.
    ///
    /// A screen asks for its Analysis in `onAppear`, and the answer arrives on the main actor a
    /// hop later. A picture taken before that is a picture of a screen nobody has said anything to
    /// yet, which is not the screen anyone wanted to see. So the screen is settled when two
    /// harvests of its words in a row are the same and `until` holds of them; if that has not
    /// happened in `settleLimit`, the test fails with the last words seen.
    static func settle(
        until condition: ([String]) -> Bool = { _ in true },
        sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        guard let window = drawing else {
            Issue.record("settle() outside a screen being drawn", sourceLocation: sourceLocation)
            return
        }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: settleLimit)
        var last: [String]?
        while true {
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(25))
            window.layoutIfNeeded()
            let now = words(in: window)
            if now == last, condition(now) { return }
            if clock.now >= deadline {
                Issue.record(
                    "the screen did not settle in \(settleLimit); it last said: \(now.joined(separator: " | "))",
                    sourceLocation: sourceLocation)
                return
            }
            last = now
        }
    }

    /// How many harvests in a row find every word where it was before the picture is taken.
    /// Counted, not timed: on a loaded host the harvests slow down with the screen they watch.
    static let stillHarvests = 10

    /// Until nothing on the screen moves, so that a screen nobody changed draws the same picture
    /// each run: scripts/screen-tests.sh fails a landing whose pictures changed and whose commits
    /// do not say how.
    ///
    /// `settle` asks only what the screen says, which is the same all through a scroll (the
    /// record's `scrollTo` animates whatever the transaction above it says) and for a moment before
    /// a second answer lands (the change a move made, weighed after the search the test waited for).
    private static func holdStill(sourceLocation: SourceLocation) async {
        guard let window = drawing else { return }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(10))
        var last = elements(in: window)
        var still = 0
        while still < stillHarvests {
            if clock.now >= deadline {
                Issue.record(
                    "the screen was still moving after 10 s; it last said: \(last.map(\.text).joined(separator: " | "))",
                    sourceLocation: sourceLocation)
                return
            }
            try? await Task.sleep(for: .milliseconds(25))
            window.layoutIfNeeded()
            let now = elements(in: window)
            still = now == last ? still + 1 : 0
            last = now
        }
    }

    /// A picture as RGBA pixels, so a test can hold a screen to something the words cannot say.
    ///
    /// The board's edges and the advantage bar's two ends are the things worth this: a bar whose
    /// white end is on the left when Black is at the bottom of the board reads 「优势条」 to the
    /// accessibility tree exactly as well as the right way round, and says the opposite of the
    /// number printed beside it to the one person who can see it.
    struct Pixels {
        let bytes: [UInt8]
        let width: Int
        let height: Int

        /// Light-mode board squares touching both edges; inset boards cannot satisfy this.
        var fullWidthBoardRows: Int {
            func wood(_ colour: (r: Int, g: Int, b: Int)) -> Bool {
                colour.r > 176 && colour.b < 192 && colour.r - colour.b > 50
            }
            return (0..<height).filter {
                wood(colour(x: 0, y: $0)) && wood(colour(x: width - 1, y: $0))
            }.count
        }

        init?(of url: URL) {
            guard let image = UIImage(contentsOfFile: url.path)?.cgImage else { return nil }
            let width = image.width
            let height = image.height
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            guard
                let context = CGContext(
                    data: &bytes, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return nil }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            self.bytes = bytes
            self.width = width
            self.height = height
        }

        /// What it looks like at one pixel — top-left origin, the way a picture is looked at.
        func colour(x: Int, y: Int) -> (r: Int, g: Int, b: Int) {
            let offset = (y * width + x) * 4
            return (Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
        }

        /// Three pixels to the point on a screen drawn by this suite, which some of these readings
        /// have to be stated in to mean anything.
        func pixelsPerPoint(of size: CGSize) -> CGFloat { CGFloat(width) / size.width }
    }

    /// Everything on screen that has a word attached to it.
    static func words(in view: UIView) -> [String] { elements(in: view).map(\.text) }

    /// Every word on screen, with where it was drawn in `view`'s points.
    static func elements(in view: UIView) -> [Word] {
        var found: [Word] = []
        var seen: Set<ObjectIdentifier> = []
        harvest(view, from: view, into: &found, seen: &seen)
        return found
    }

    /// Uses the real accessibility action on the rendered control; no app state is bypassed.
    static func activate(_ label: String, in window: UIWindow) -> Bool {
        var seen: Set<ObjectIdentifier> = []
        func visit(_ node: Any) -> Bool {
            guard let object = node as? NSObject,
                  seen.insert(ObjectIdentifier(object)).inserted else { return false }
            if object.accessibilityLabel == label, object.accessibilityActivate() { return true }
            // UIKit confirmation-dialog rows do not implement accessibilityActivate. Invoke
            // their native selection action, not the app callback. This private selector stays
            // in the simulator test helper and is checked at runtime for SDK compatibility.
            let select = NSSelectorFromString("invokeInterfaceAction")
            if object.accessibilityLabel == label, object.responds(to: select) {
                object.perform(select)
                return true
            }
            if let elements = object.accessibilityElements {
                for element in elements where visit(element) { return true }
            } else {
                let count = object.accessibilityElementCount()
                if count != NSNotFound, count > 0 {
                    for index in 0..<count {
                        if let element = object.accessibilityElement(at: index), visit(element) { return true }
                    }
                }
            }
            if let view = object as? UIView {
                for child in view.subviews where visit(child) { return true }
            }
            return false
        }
        return visit(window)
    }

    /// Walks views and accessibility elements together, because SwiftUI draws its text into a
    /// handful of layers and hangs the words off elements that are not views at all.
    ///
    /// An element's frame is given in screen points; it comes back in `root`'s.
    /// `frame` cut to what the scroll views holding `object` show of it, or nil when none does.
    ///
    /// A scroll view shows its bounds less the insets its bars take, and cuts only along the way
    /// it scrolls: a list too wide for its screen is still too wide, but its fortieth row being
    /// under the fold is what a list is for.
    private static func shown(_ frame: CGRect, of object: NSObject, in root: UIView) -> CGRect? {
        var cut: CGRect?
        var ancestor = view(of: object)
        while let current = ancestor {
            if let scroller = current as? UIScrollView, scroller !== object {
                let inset = scroller.adjustedContentInset
                let showing = scroller.bounds.inset(by: inset)
                var window = root.convert(showing, from: scroller)
                let tall = scroller.contentSize.height > showing.height + 0.5
                let wide = scroller.contentSize.width > showing.width + 0.5
                if !tall { window = CGRect(x: window.minX, y: -.greatestFiniteMagnitude / 2,
                                           width: window.width, height: .greatestFiniteMagnitude) }
                if !wide { window = CGRect(x: -.greatestFiniteMagnitude / 2, y: window.minY,
                                           width: .greatestFiniteMagnitude, height: window.height) }
                if tall || wide { cut = (cut ?? frame).intersection(window) }
            }
            ancestor = current.superview
        }
        return cut
    }

    /// The region over which the window hands a touch to the same view as at `frame`'s centre,
    /// when that view is in a navigation bar; nil anywhere else. Found by hit-testing out from the
    /// centre along both axes, half a point at a time, as far as a finger could need (44 pt).
    ///
    /// Only bar items: SwiftUI's own controls answer a hit test with the hosting view that holds
    /// the whole screen, so the same walk would call a 27 pt button as tall as the screen.
    private static func reach(of frame: CGRect, in root: UIView) -> CGRect? {
        let centre = CGPoint(x: frame.midX, y: frame.midY)
        guard !frame.isEmpty, let hit = root.hitTest(centre, with: nil) else { return nil }
        var ancestor: UIView? = hit
        while let view = ancestor, !(view is UINavigationBar) { ancestor = view.superview }
        guard ancestor != nil else { return nil }
        func lands(_ dx: CGFloat, _ dy: CGFloat) -> Bool {
            root.hitTest(CGPoint(x: centre.x + dx, y: centre.y + dy), with: nil) === hit
        }
        func extent(_ dx: CGFloat, _ dy: CGFloat) -> CGFloat {
            var step: CGFloat = 0
            while step < 44, lands(dx * (step + 0.5), dy * (step + 0.5)) { step += 0.5 }
            return step + 0.25  // the edge is between the last point that lands and the first that misses
        }
        let left = extent(-1, 0), right = extent(1, 0), up = extent(0, -1), down = extent(0, 1)
        return CGRect(x: centre.x - left, y: centre.y - up, width: left + right, height: up + down)
    }

    /// The view an element is, or the nearest one holding it.
    private static func view(of object: NSObject) -> UIView? {
        // Swift sees `accessibilityContainer` only on UIAccessibilityElement; every element answers it.
        let up = NSSelectorFromString("accessibilityContainer")
        func container(of node: NSObject) -> NSObject? {
            node.responds(to: up) ? node.perform(up)?.takeUnretainedValue() as? NSObject : nil
        }
        var node: NSObject? = container(of: object)
        var view: UIView? = object as? UIView
        for _ in 0..<64 where view == nil {
            guard let current = node else { break }
            view = current as? UIView
            node = container(of: current)
        }
        return view
    }

    /// The frame, in `root`'s points, of the list row `frame` is the whole content of: across, the
    /// row's cell less its content's layout margins, to the point; down, inside those margins and
    /// centred in them, to the point. Nil for anything else — a small button beside a row's text
    /// is not its row's content, and is pressed only where it is.
    ///
    /// Down is held to the centre, not to the margins' edges, because the runtimes put the row's
    /// vertical inset in different places: iOS 27.2's cell content view has it as its top and
    /// bottom margins, 27.3's has none and SwiftUI insets the content itself (a picker 34 pt in a
    /// 52 pt row on both).
    private static func row(filledBy frame: CGRect, of object: NSObject, in root: UIView) -> CGRect? {
        var ancestor = view(of: object)
        while let current = ancestor, !(current is UICollectionViewCell) { ancestor = current.superview }
        guard let cell = ancestor as? UICollectionViewCell else { return nil }
        let content = cell.contentView
        let inside = root.convert(content.bounds.inset(by: content.layoutMargins), from: content)
        let across = abs(inside.minX - frame.minX) <= 1 && abs(inside.maxX - frame.maxX) <= 1
        let down = frame.minY >= inside.minY - 1 && frame.maxY <= inside.maxY + 1
            && abs(inside.midY - frame.midY) <= 1
        return across && down ? root.convert(cell.bounds, from: cell) : nil
    }

    private static func harvest(
        _ node: Any, from root: UIView, into found: inout [Word], seen: inout Set<ObjectIdentifier>
    ) {
        guard let object = node as? NSObject,
            seen.insert(ObjectIdentifier(object)).inserted
        else { return }

        let label = object.accessibilityLabel.flatMap { $0.isEmpty ? nil : $0 }
        let value = object.accessibilityValue.flatMap { $0.isEmpty ? nil : $0 }
        if label != nil || value != nil {
            let onScreen = object.accessibilityFrame
            let frame =
                (root as? UIWindow ?? root.window)?.windowScene.map { root.convert(onScreen, from: $0.coordinateSpace) }
                ?? onScreen
            for text in [label, value].compactMap(\.self) {
                found.append(Word(
                    text: text, frame: frame, traits: object.accessibilityTraits,
                    shown: shown(frame, of: object, in: root), kind: String(describing: type(of: object)),
                    reach: object.accessibilityTraits.contains(.button) ? reach(of: frame, in: root) : nil,
                    row: row(filledBy: frame, of: object, in: root)))
            }
        }

        if let elements = object.accessibilityElements {
            for element in elements { harvest(element, from: root, into: &found, seen: &seen) }
        } else {
            let count = object.accessibilityElementCount()
            if count != NSNotFound, count > 0 {
                for index in 0..<count {
                    guard let element = object.accessibilityElement(at: index) else { continue }
                    harvest(element, from: root, into: &found, seen: &seen)
                }
            }
        }

        if let view = object as? UIView {
            for subview in view.subviews { harvest(subview, from: root, into: &found, seen: &seen) }
        }
    }
}
