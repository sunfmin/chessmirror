import Foundation
import Synchronization

/// Live consumers share one search per position, ending at the 搜索预算 — ten seconds or depth
/// twenty unless the player set otherwise. A view leaving detaches its listener, not the shared
/// work. Finished results survive navigation and, on device, relaunch, including results short
/// of the depth.
///
/// **The store keeps the deepest result it knows** (docs/adr/0041). A 复判 asks for a position
/// deeper — `deeper`, eight plies past the budget in six times the time — and when that finishes it replaces the everyday
/// entry, so the badge, the finder and the next 细判 there read the deeper answer without
/// searching. A deeper search nobody is waiting for any more is cancelled and writes nothing:
/// what it reached is in the engine's hash table, not in here, and the next ask continues from it.
public actor PositionSearches {
    /// The 搜索预算 every live search runs on (GLOSSARY.md): one for the whole process, because
    /// it is a fact about the app and not about any one store or session — judgement, the
    /// finder, the engine's own move and a move a thumb asked for are all this one search, and a
    /// caller standing in for a finished one has no business restating it. The standard budget
    /// until the app sets the one the player chose.
    public static var limit: SearchLimit {
        get { limits.withLock { $0 } }
        set { limits.withLock { $0 = newValue } }
    }
    private static let limits = Mutex(SearchLimit.standard)

    /// The Depth the budget names: where a search stops when the depth is what stops it.
    public static var depth: Int { limit.depth }
    public static var budget: SearchBudget { limit.budget }
    /// What a 复判 takes both ends of a 试招 to: the same deeper level for each, bounded the same
    /// way, so the search stays bounded and the pause gate treats it like any other.
    public static var deeperDepth: Int { limit.deeper.depth }
    public static var deeper: SearchBudget { limit.deeper.budget }

    private struct Listener {
        let continuation: AsyncStream<Analysis>.Continuation
        /// Whether this reader is satisfied only by `deeperDepth`, or by any finished search.
        let wantsDeeper: Bool
    }

    private struct Entry {
        /// The deepest analysis this store has committed to for the position.
        var latest: Analysis?
        /// Whether a search of the position has run to its end, at any depth.
        var finished = false
        /// Whether a move has already been played out of what this entry holds (docs/adr/0049).
        /// A result restored from disk is spent from the moment it is read back: whatever game
        /// it was searched for has been played.
        var spent = false
        /// The search in flight, if one is.
        var running: SearchBudget?
        var search: Task<Void, Never>?
        var listeners: [UUID: Listener] = [:]

        var isDeepEnough: Bool { finished && (latest?.depth ?? 0) >= PositionSearches.deeperDepth }
        var hasDeeperListener: Bool { listeners.values.contains(where: \.wantsDeeper) }
    }

    private var entries: [String: Entry] = [:]
    private var tail: Task<Void, Never>?
    /// The position the engine is searching right now, and how many searches are queued behind
    /// it (`yieldIfAbandoned`).
    private var current: String?
    private var waiting = 0
    private let storage: URL?

    public init(storage: URL? = nil) {
        self.storage = storage
        if let storage, let data = try? Data(contentsOf: storage),
           let saved = try? JSONDecoder().decode([String: Analysis].self, from: data) {
            entries = saved.mapValues { Entry(latest: $0, finished: true, spent: true) }
        }
    }

    /// Clocks and reversible history matter to draws; visual placement alone is unsafe.
    nonisolated static func key(_ game: Game) -> String {
        let fields = game.state.fen.split(separator: " ")
        let fen = fields.prefix(5).joined(separator: " ")
        let reversible = Int(fields[4]) ?? 0
        let history = (max(0, game.plies.count - reversible)..<game.plies.count).compactMap {
            game.rewound(to: $0)?.state.fen.split(separator: " ").prefix(4).joined(separator: " ")
        }.sorted().joined(separator: "|")
        return fen + "|" + history
    }

    /// The position's analysis as it arrives, ending when a search of the position has: at the
    /// everyday `budget`, or — asked with `deeper` — not before the position is known at
    /// `deeperDepth` or a deeper search has run out of its minute.
    ///
    /// `playing` marks the one reader that plays a move out of what it reads: the opponent
    /// (docs/adr/0049). **A stored result answers one such reader and no more.** For every other
    /// reader a stored result is the position's answer for ever — that is what makes 细判, the
    /// badge and a hint free — but an opponent answered that way twice is an opponent replaying a
    /// game it has already played, move for move, at the speed of a disk read. So the first ask
    /// is still free, which is what keeps 把关's own judgement of the move just played standing
    /// in for the reply's search, and the second ask searches again.
    public nonisolated func analyse(
        _ game: Game, using engine: any Engine, budget: SearchBudget = PositionSearches.budget,
        playing: Bool = false
    ) -> AsyncStream<Analysis> {
        let id = UUID()
        let wantsDeeper = budget == Self.deeper
        return AsyncStream { continuation in
            let registration = Task {
                await self.subscribe(
                    game, engine: engine, id: id, wantsDeeper: wantsDeeper, playing: playing,
                    continuation: continuation
                )
            }
            continuation.onTermination = { _ in
                Task {
                    await registration.value
                    await self.detach(id, from: Self.key(game))
                }
            }
        }
    }

    private func subscribe(_ game: Game, engine: any Engine, id: UUID, wantsDeeper: Bool,
                           playing: Bool, continuation: AsyncStream<Analysis>.Continuation) {
        let key = Self.key(game)
        var entry = entries[key] ?? Entry()
        // A result that has already had a move played out of it is spent for that purpose: what
        // it holds is not handed to a second opponent and cannot end that stream, so the search
        // runs again. Reading it costs the spend either way — the search this starts is the one
        // the move will be played out of.
        let spent = playing && entry.spent
        if playing { entry.spent = true }
        if let latest = entry.latest, !spent { continuation.yield(latest) }
        if !spent, wantsDeeper ? entry.isDeepEnough : entry.finished {
            entries[key] = entry
            continuation.finish()
            return
        }
        entry.listeners[id] = Listener(continuation: continuation, wantsDeeper: wantsDeeper)
        entries[key] = entry
        guard entry.running == nil else { return }
        // The everyday search first, always: a position nobody has looked at is answered at the
        // depth every other live answer is worth before anyone goes deeper, so a reader that
        // wants only that is not made to wait a minute for it. A spent position searched again
        // asks for that same everyday search, never for the deeper one: the opponent wants the
        // budget its move is played on, not a minute of it.
        start(
            key, game: game, engine: engine,
            budget: entry.finished && !spent ? Self.deeper : Self.budget
        )
    }

    private func start(_ key: String, game: Game, engine: any Engine, budget: SearchBudget) {
        entries[key]?.running = budget
        let previous = tail
        waiting += 1
        yieldIfAbandoned()
        let search = Task {
            await previous?.value
            waiting -= 1
            guard entries[key]?.listeners.isEmpty == false, !engine.isPaused else {
                abandon(key)
                return
            }
            // Cancelled before it began, for a reader who has gone, with another one since: that
            // one is answered by a search of its own, queued like any other (`finish`).
            guard !Task.isCancelled else {
                entries[key]?.running = nil
                entries[key]?.search = nil
                start(key, game: game, engine: engine, budget: budget)
                return
            }
            current = key
            var reached: Analysis?
            // Two lines cover tactics too; never launch a wider second pass.
            for await snapshot in engine.analyse(game, budget: budget, lines: 2) {
                // Cancelled, the loop runs out through the stream, never `break`s out of it: the
                // next `next()` is what tells the engine to stop. Breaking leaves the stream
                // unfinished, and an engine whose stream is held elsewhere searches on
                // (chessmirror#10).
                guard !Task.isCancelled else { continue }
                guard !snapshot.isPartial, snapshot.best != nil else { continue }
                reached = snapshot
                // An everyday search commits as it climbs, as it always has, but never downwards:
                // a fresh search of a position a 复判 already answered deeper would otherwise put
                // the shallower answer back (docs/adr/0041). A deeper search commits only when it
                // finishes: cancelled, it leaves the entry as it was.
                if budget != Self.deeper, snapshot.depth >= (entries[key]?.latest?.depth ?? 0) {
                    entries[key]?.latest = snapshot
                }
                for listener in entries[key]?.listeners.values ?? [:].values {
                    listener.continuation.yield(snapshot)
                }
            }
            current = nil
            finish(key, game: game, engine: engine, budget: budget, reached: reached, cancelled: Task.isCancelled)
        }
        entries[key]?.search = search
        tail = search
    }

    /// Stops the search in flight when nobody is reading it and somebody is waiting behind it.
    ///
    /// A search runs on after its readers leave so the position has its answer, and that is
    /// right while the engine has nothing else to do. Searches run one at a time, though, and
    /// on a phone one is ten seconds: leave a drill while its position is still being searched
    /// and the next drill's board waits out the rest of that clock with no number on it, and a
    /// bar with no number draws a level game — 「一直是 50% 50%」. What the stopped search had
    /// climbed to is kept (`latest` commits as it climbs) and the entry stays unfinished, so the
    /// next reader of that position picks the search back up out of the engine's hash table.
    private func yieldIfAbandoned() {
        guard waiting > 0, let current, entries[current]?.listeners.isEmpty == true else { return }
        entries[current]?.search?.cancel()
    }

    /// No search started, so there is nothing new to keep: the readers are let go, and an entry
    /// that never held a result is dropped.
    private func abandon(_ key: String) {
        guard var entry = entries[key] else { return }
        let listeners = entry.listeners
        entry.listeners.removeAll()
        entry.running = nil
        entry.search = nil
        entries[key] = entry.finished ? entry : nil
        for listener in listeners.values { listener.continuation.finish() }
    }

    private func detach(_ id: UUID, from key: String) {
        guard var entry = entries[key] else { return }
        entry.listeners[id] = nil
        entries[key] = entry
        // A deeper search is for whoever asked for it. With nobody left waiting it is stopped,
        // where the everyday search runs on: that one is the position's answer for everybody.
        if entry.running == Self.deeper, !entry.hasDeeperListener { entry.search?.cancel() }
        yieldIfAbandoned()
    }

    private func finish(
        _ key: String, game: Game, engine: any Engine, budget: SearchBudget,
        reached: Analysis?, cancelled: Bool
    ) {
        guard var entry = entries[key] else { return }
        entry.running = nil
        entry.search = nil
        if !cancelled {
            if budget == Self.deeper, let reached, reached.depth >= (entry.latest?.depth ?? 0) {
                entry.latest = reached
            }
            entry.finished = true
        }
        // A search is cancelled only once nobody it was for is reading it (`yieldIfAbandoned`,
        // `detach`), so a reader still here joined it after it was let go: the shared search was
        // the answer it was waiting for, and it is owed one. Let go with nothing, it was a badge
        // that never came, because nothing asks again: a game opened under way showed no change
        // for its last move in 5 to 31 openings of 1000 (`OpenedGameChangeTests`). The search
        // starts again for it, behind whatever the cancel made way for.
        if cancelled, !entry.listeners.isEmpty {
            entries[key] = entry
            start(key, game: game, engine: engine, budget: budget)
            return
        }
        // An everyday search ending is the end for everyday readers; the ones that asked for
        // more keep listening, and the deeper search starts for them. A deeper search ending at
        // depth or out of time is the end for everyone still here.
        let staying = !cancelled && budget != Self.deeper
        let leaving = entry.listeners.filter { !staying || !$0.value.wantsDeeper }
        for id in leaving.keys { entry.listeners[id] = nil }
        entries[key] = entry
        for listener in leaving.values { listener.continuation.finish() }
        if !cancelled, let storage {
            let saved = entries.filter { $0.value.finished }.compactMapValues(\.latest)
            if let data = try? JSONEncoder().encode(saved) {
                try? FileManager.default.createDirectory(at: storage.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: storage, options: .atomic)
            }
        }
        if staying, entry.hasDeeperListener {
            start(key, game: game, engine: engine, budget: Self.deeper)
        }
    }
}

extension Engine {
    public func analysePosition(
        _ game: Game, budget: SearchBudget = PositionSearches.budget, playing: Bool = false
    ) -> AsyncStream<Analysis> {
        positionSearches.analyse(game, using: self, budget: budget, playing: playing)
    }

    public func positionResult(
        _ game: Game, budget: SearchBudget = PositionSearches.budget
    ) async -> Analysis? {
        var last: Analysis?
        for await snapshot in analysePosition(game, budget: budget) {
            guard !Task.isCancelled else { return nil }
            last = snapshot
        }
        return Task.isCancelled ? nil : last
    }
}
