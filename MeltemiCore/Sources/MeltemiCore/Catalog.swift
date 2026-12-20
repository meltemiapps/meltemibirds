// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation
import SQLite3

/// A read-only SQLite file. One lock guards the connection, so any thread may ask.
final class Database: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSLock()
    init?(_ url: URL) { guard sqlite3_open_v2("file:" + (url.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? url.path) + "?immutable=1", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else { sqlite3_close(db); return nil } }
    deinit { sqlite3_close(db) }

    struct Row {
        let s: OpaquePointer
        func int(_ i: Int32) -> Int { Int(sqlite3_column_int64(s, i)) }
        func text(_ i: Int32) -> String? { sqlite3_column_text(s, i).map { String(cString: $0) } }
        func data(_ i: Int32) -> Data? { sqlite3_column_blob(s, i).map { Data(bytes: $0, count: Int(sqlite3_column_bytes(s, i))) } }
    }
    func rows<T>(_ sql: String, _ values: [Any] = [], _ make: (Row) -> T) -> [T] {
        lock.lock(); defer { lock.unlock() }
        var s: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &s, nil) == SQLITE_OK, let s else { assertionFailure(String(cString: sqlite3_errmsg(db))); return [] }
        defer { sqlite3_finalize(s) }
        for (i, v) in values.enumerated() {
            if let n = v as? Int { sqlite3_bind_int64(s, Int32(i + 1), Int64(n)) }
            else { sqlite3_bind_text(s, Int32(i + 1), "\(v)", -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) }
        }
        var out: [T] = []
        while sqlite3_step(s) == SQLITE_ROW { out.append(make(Row(s: s))) }
        return out
    }
}

/// Every bird species of the world, offline. Names come from the IOC World Bird List and Wikidata.
public final class Catalog: Sendable {
    public struct Article: Hashable, Sendable { public let title, body, language: String }
    public struct Filter: Hashable, Sendable {
        public var search = "", group: BirdGroup?, habitat: Habitat?, country: String?, month: Int?, threatened = false, ids: [Int]?
        public init(search: String = "", group: BirdGroup? = nil, habitat: Habitat? = nil, country: String? = nil, month: Int? = nil, threatened: Bool = false, ids: [Int]? = nil) { self.search = search; self.group = group; self.habitat = habitat; self.country = country; self.month = month; self.threatened = threatened; self.ids = ids }
    }
    private let birds: Database
    private let texts, photos: Database?
    private let folder: URL

    public init?(folder: URL) {
        guard let b = Database(folder.appending(path: "birds.db")) else { return nil }
        birds = b; self.folder = folder
        func extra(_ n: String) -> Database? { let u = folder.appending(path: n); return FileManager.default.fileExists(atPath: u.path) ? Database(u) : nil }
        texts = extra("texts.db"); photos = extra("photos.db")
    }
    /// The database inside the app that is running.
    public static let shared: Catalog? = Bundle.main.url(forResource: "birds", withExtension: "db").flatMap { Catalog(folder: $0.deletingLastPathComponent()) }

    private static let columns = "s.id, s.sci, s.ord, s.family, s.grp, s.habitat, s.iucn, s.author, s.breeding, s.winter, coalesce(n.name, e.name, s.sci), s.media"
    private static func species(_ r: Database.Row) -> Species {
        let media = r.int(11)
        return Species(id: r.int(0), scientific: r.text(1) ?? "", order: r.text(2) ?? "", family: r.text(3) ?? "", group: r.text(4).flatMap(BirdGroup.init) ?? .tropical, habitat: r.text(5).flatMap(Habitat.init) ?? .forest,
                       status: r.text(6).flatMap(Status.init), author: r.text(7), breeding: r.text(8), winter: r.text(9), name: r.text(10) ?? "", hasPhoto: media & 1 > 0, hasSound: media & 2 > 0, hasVideo: media & 4 > 0)
    }
    private static let joins = "FROM species s LEFT JOIN name n ON n.id = s.id AND n.lang = ?1 LEFT JOIN name e ON e.id = s.id AND e.lang = 'en'"

    public func species(_ f: Filter, language: String, limit: Int = 12_000) -> [Species] {
        var sql = "SELECT \(Self.columns) \(Self.joins)", tests: [String] = [], values: [Any] = [Languages.data(language)], order = "s.id"
        func bind(_ v: Any) -> String { values.append(v); return "?\(values.count)" }
        if let c = f.country {
            let k = bind(c); sql += " JOIN presence p ON p.id = s.id AND p.country = \(k)"
            if let m = f.month { tests.append("(p.months = 0 OR (p.months >> \(2 * (m - 1))) & 3 >= 2) AND p.tier >= 2"); order = "(p.months >> \(2 * (m - 1))) & 3 DESC, p.rank" } else { order = "p.rank" }
        }
        if let g = f.group { tests.append("s.grp = \(bind(g.rawValue))") }
        if let h = f.habitat { tests.append("s.habitat = \(bind(h.rawValue))") }
        if f.threatened { tests.append("s.iucn IN ('VU','EN','CR','EW')") }
        if let ids = f.ids { tests.append("s.id IN (\(ids.map(String.init).joined(separator: ",")))") }
        let q = Languages.fold(f.search.trimmingCharacters(in: .whitespacesAndNewlines))
        if !q.isEmpty {
            let safe = q.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "%", with: "\\%").replacingOccurrences(of: "_", with: "\\_")
            let any = bind("%\(safe)%"), start = bind("\(safe)%"), word = bind("% \(safe)%")
            tests.append("(n.fold LIKE \(any) ESCAPE '\\' OR e.fold LIKE \(any) ESCAPE '\\' OR lower(s.sci) LIKE \(any) ESCAPE '\\')")
            order = "CASE WHEN n.fold LIKE \(start) ESCAPE '\\' THEN 0 WHEN n.fold LIKE \(word) ESCAPE '\\' THEN 1 ELSE 2 END, s.fame DESC"
        }
        if !tests.isEmpty { sql += " WHERE " + tests.joined(separator: " AND ") }
        return birds.rows(sql + " ORDER BY \(order) LIMIT \(limit)", values, Self.species)
    }
    public func species(_ id: Int, language: String) -> Species? { birds.rows("SELECT \(Self.columns) \(Self.joins) WHERE s.id = ?2", [Languages.data(language), id], Self.species).first }
    public func relatives(of s: Species, language: String, limit: Int = 12) -> [Species] {
        birds.rows("SELECT \(Self.columns) \(Self.joins) WHERE s.family = ?2 AND s.id != ?3 ORDER BY (substr(s.sci, 1, instr(s.sci, ' ')) = ?4) DESC, s.fame DESC LIMIT \(limit)", [Languages.data(language), s.family, s.id, String(s.scientific.prefix { $0 != " " }) + " "], Self.species)
    }
    public func names(_ id: Int) -> [String: String] { Dictionary(birds.rows("SELECT lang, name FROM name WHERE id = ?1", [id]) { ($0.text(0) ?? "", $0.text(1) ?? "") }, uniquingKeysWith: { a, _ in a }) }
    public func family(_ family: String, language: String) -> String { birds.rows("SELECT title FROM family WHERE family = ?1 AND lang IN (?2, 'en') ORDER BY lang = 'en' LIMIT 1", [family, Languages.data(language)]) { $0.text(0) ?? family }.first ?? family }
    public func counts() -> [BirdGroup: Int] { Dictionary(birds.rows("SELECT grp, count(*) FROM species GROUP BY grp") { ($0.text(0).flatMap(BirdGroup.init) ?? .tropical, $0.int(1)) }, uniquingKeysWith: +) }
    public func total() -> Int { birds.rows("SELECT count(*) FROM species") { $0.int(0) }.first ?? 0 }
    public func presence(_ id: Int, in country: String) -> Presence? { birds.rows("SELECT tier, months FROM presence WHERE country = ?1 AND id = ?2", [country, id]) { Presence(tier: .init(rawValue: $0.int(0)) ?? .rare, packed: $0.int(1)) }.first }
    /// Countries with regular or rare records, for the map.
    public func countries(_ id: Int) -> [String: Presence.Tier] { Dictionary(birds.rows("SELECT country, tier FROM presence WHERE id = ?1", [id]) { ($0.text(0) ?? "", Presence.Tier(rawValue: $0.int(1)) ?? .rare) }, uniquingKeysWith: { a, _ in a }) }
    public func count(in country: String) -> Int { birds.rows("SELECT count(*) FROM presence WHERE country = ?1", [country]) { $0.int(0) }.first ?? 0 }
    public func credits(_ id: Int) -> [Credit] { birds.rows("SELECT kind, author, license, page FROM credit WHERE id = ?1", [id]) { Credit(kind: $0.text(0).flatMap(Credit.Kind.init) ?? .photo, author: $0.text(1) ?? "", license: $0.text(2) ?? "", page: $0.text(3) ?? "") } }

    /// The opening of the Wikipedia article in the person's language, or in English.
    public func article(_ id: Int, language: String) -> Article? {
        texts?.rows("SELECT lang, title, body FROM article WHERE id = ?1 AND lang IN (?2, 'en') ORDER BY lang = 'en' LIMIT 1", [id, Languages.data(language)]) { r in
            let body = r.data(2).flatMap { try? ($0 as NSData).decompressed(using: .zlib) as Data }.map { String(decoding: $0, as: UTF8.self) } ?? ""
            return Article(title: r.text(1) ?? "", body: body, language: r.text(0) ?? "en")
        }.first
    }
    public func photo(_ id: Int) -> Data? { photos?.rows("SELECT data FROM photo WHERE id = ?1", [id]) { $0.data(0) }.first ?? Library.photo(id) }
    public func sound(_ id: Int) -> URL? { file("a\(id).m4a") }
    public func video(_ id: Int) -> URL? { file("v\(id).mp4") }
    private func file(_ n: String) -> URL? { [folder.appending(path: n), folder.appending(path: "Media/" + n)].first { FileManager.default.fileExists(atPath: $0.path) } }
}
