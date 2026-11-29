import Foundation

/// The sites' address grammar: every URL a site's games are asked for at, and every URL of
/// theirs read back for what it names (docs/adr/0014, 0045).
///
/// One home, because the same facts were read in more than one place: which hosts are
/// lichess's, chess.com's and 国象联盟's; where on lichess a study, a game and a player's
/// games live; where on chess.com a player's archives live and what a game's link ends in.
/// What goes out is `candidateURLs`, `recentGamesURL`, `chessComArchivesURL` and
/// `chesseaseGame`; what comes back is `siteGameID` (dedup) and the readings
/// `Error.from(status:url:)` makes of a failed URL. Everything else here is private to it.
extension PGNImport {

    /// The URLs to try, in order, for a pasted link.
    ///
    /// Nil for input that is not a link at all. A lichess study page exports its whole
    /// study one suffix away — the site URL plus `.pgn` is the documented endpoint —
    /// so a study URL that is not already the export gets two candidates: itself
    /// (which works when it is already a PGN wearing a study's URL, e.g. a chapter
    /// export) and the study-level `.pgn`, which is what actually holds every chapter.
    /// A chapter *page* URL falls through its HTML to the study export, which is what
    /// pasting a chapter link out of a browser should do: import the whole study.
    ///
    /// The scheme is added when a paste drops it, because "lichess.org/study/x" is
    /// what a person copies and it is not this function's business to make them type
    /// `https://`.
    public static func candidateURLs(for input: String) -> [URL]? {
        var raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        if !raw.contains("://") { raw = "https://" + raw }
        guard let url = URL(string: raw), let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme), url.host != nil
        else { return nil }
        if let studyID = lichessStudyID(from: url) {
            return [url, URL(string: "https://lichess.org/study/\(studyID).pgn")!]
        }
        // A game page holds no PGN at all, so there is nothing to fall through from: the
        // export is the only candidate, and if the guess at the id was wrong the 404 says so.
        if let gameID = lichessGameID(from: url) { return [gameExportURL(gameID)] }
        return [url]
    }

    /// The export endpoint for one lichess game.
    private static func gameExportURL(_ id: String) -> URL {
        URL(string: "https://lichess.org/game/export/\(id)?evals=true&clocks=false")!
    }

    /// A player's recent games on lichess, most recent first — nil for anything that is not a
    /// username. `count` is taken as given: `FetchPlan.recent` is where a slip is clamped.
    ///
    /// With `since`, only the games begun after it — what 自动拉局 carries on from. lichess counts
    /// `since` in milliseconds and includes a game begun on it, so the ask starts a second later.
    public static func recentGamesURL(user: String, count: Int, since: Date? = nil) -> URL? {
        guard let name = username(user, on: .lichess) else { return nil }
        var query = "max=\(count)&evals=true&clocks=false&sort=dateDesc"
        if let since {
            query += "&since=\(Int64((since.timeIntervalSince1970 + 1) * 1000))"
        }
        return URL(string: "https://lichess.org/api/games/user/\(name)?\(query)")
    }

    /// The list of a chess.com player's monthly archives — nil for anything that is not a
    /// username. chess.com hands games over a month at a time, so "the last few" is a walk
    /// back from the newest month (`FetchPlan.recentChessCom`), and this is where the walk starts.
    public static func chessComArchivesURL(user: String) -> URL? {
        guard let name = username(user, on: .chessCom) else { return nil }
        return URL(string: "https://api.chess.com/pub/player/\(name.lowercased())/games/archives")
    }

    /// The name as the site would accept it — nil when what was typed is not a username there.
    ///
    /// The `@` people type in front of a handle is not part of it. Beyond that: letters,
    /// digits, underscores and hyphens, which is what both sites allow. Anything else — a
    /// space, a slash, a whole URL pasted into the wrong field — is not one.
    static func username(_ typed: String, on site: Site) -> String? {
        var name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.hasPrefix("@") { name.removeFirst() }
        guard site != .chessease, !name.isEmpty, name.count <= 30,
            name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") })
        else { return nil }
        return name
    }

    /// The player a chess.com API URL is about, nil for any other URL.
    static func chessComPlayer(in url: URL) -> String? {
        guard url.host?.lowercased() == "api.chess.com" else { return nil }
        let parts = url.pathComponents
        guard parts.count >= 4, parts[1] == "pub", parts[2] == "player" else { return nil }
        return parts[3]
    }

    static func isLichess(_ url: URL) -> Bool { host(of: url, isOn: "lichess.org") }


    /// The game a 国象联盟 share link carries — nil for a link that is not one.
    ///
    /// 国象联盟 has no export endpoint. What it has is a share link whose fragment *is* the
    /// game: `app.chessease.net/pgn/#…`, the part after the `#` being a JSON object, brotli
    /// compressed and base64url encoded, whose `p` is the PGN. Nothing is fetched; the link is
    /// read the way the site's own viewer reads it. A link that has the shape but will not
    /// decode is a share link cut short, and `.unreadableShare` says so.
    public static func chesseaseGame(in input: String) -> Result<String, Error>? {
        var raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if !raw.contains("://") { raw = "https://" + raw }
        guard let url = URL(string: raw), host(of: url, isOn: "chessease.net") else { return nil }
        guard let fragment = url.fragment, !fragment.isEmpty else { return .failure(.unreadableShare) }
        var padded = fragment
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while padded.count % 4 != 0 { padded += "=" }
        guard let packed = Data(base64Encoded: padded),
            let unpacked = Brotli.decode(packed),
            let object = try? JSONSerialization.jsonObject(with: unpacked) as? [String: Any],
            let pgn = object["p"] as? String, !pgn.isEmpty
        else { return .failure(.unreadableShare) }
        return .success(pgn)
    }

    /// The study a lichess URL names, nil for anything else or for a URL that is
    /// already an export. The study id is the first path component after `/study/`;
    /// anything after it is a chapter, and anything before the study id is a
    /// different page.
    private static func lichessStudyID(from url: URL) -> String? {
        guard isLichess(url) else { return nil }
        let parts = url.pathComponents
        guard parts.count >= 3, parts[1] == "study", !parts[2].isEmpty else { return nil }
        let studyID = parts[2]
        guard !studyID.hasSuffix(".pgn") else { return nil }
        return studyID
    }

    /// The game a lichess URL names, nil for anything else.
    ///
    /// A game lives at the root of the site — `lichess.org/hf3Zpe5R` — optionally with the
    /// colour it was watched as on the end, and the id is eight characters (twelve when the
    /// link is a player's own, where the extra four are their private token). That shape is the
    /// whole test, plus a short list of the site's own pages that happen to be eight letters
    /// long. A page this misreads as a game costs one 404 and an honest error, which is why a
    /// list of a dozen names is enough and a list of every page lichess has is not needed.
    private static func lichessGameID(from url: URL) -> String? {
        guard isLichess(url) else { return nil }
        let parts = url.pathComponents.dropFirst()  // the leading "/"
        guard let first = parts.first, !first.isEmpty else { return nil }
        guard parts.count == 1 || (parts.count == 2 && ["white", "black"].contains(parts.last!))
        else { return nil }
        guard first.count == 8 || first.count == 12,
            first.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }),
            !reservedPaths.contains(first.lowercased())
        else { return nil }
        return String(first.prefix(8))
    }

    /// The site's own pages that are eight or twelve characters of letters, and so would
    /// otherwise read as game ids.
    private static let reservedPaths: Set<String> = [
        "training", "analysis", "practice", "streamer", "insights", "features", "download",
        "password", "openings", "timeline", "tournament", "broadcast", "puzzletheme",
    ]

    /// The game this file is on the site it came from, as `site:id` — nil for a file no site
    /// gave an id to. lichess writes its URL into `Site`; chess.com writes it into `Link`.
    static func siteGameID(of pgn: PGN) -> String? {
        if let site = pgn.tag(PGN.Tags.site), let url = URL(string: site),
            let id = lichessGameID(from: url)
        {
            return "lichess:\(id)"
        }
        if let link = pgn.tag(PGN.Tags.link), let url = URL(string: link),
            host(of: url, isOn: "chess.com"),
            let id = url.pathComponents.last, id.allSatisfy(\.isNumber), !id.isEmpty
        {
            return "chesscom:\(id)"
        }
        return nil
    }

    /// Whether a URL is on a site's domain: the domain itself or any host under it.
    private static func host(of url: URL, isOn domain: String) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == domain || host.hasSuffix("." + domain)
    }
}
