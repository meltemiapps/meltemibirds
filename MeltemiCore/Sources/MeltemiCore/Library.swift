// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

/// The small data set that the app, the watch app and every widget carry.
public enum Library {
    private static func read<T: Decodable>(_ name: String, _ type: T.Type) -> T? {
        Bundle.module.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
    public static let featured: [Featured] = read("featured", [Featured].self) ?? []
    public static let hotspots: [Hotspot] = read("hotspots", [Hotspot].self) ?? []
    public static func story(_ id: Int) -> Featured? { featured.first { $0.id == id } }
    public static func photo(_ id: Int) -> Data? { Bundle.module.url(forResource: "f\(id)", withExtension: "webp").flatMap { try? Data(contentsOf: $0) } }

    public static func hotspots(in country: String) -> [Hotspot] { hotspots.filter { $0.country == country } }
    public static func nearest(to p: Position, count: Int = 4) -> [Hotspot] { Array(hotspots.sorted { p.kilometres(to: $0.position) < p.kilometres(to: $1.position) }.prefix(count)) }

    /// The same bird for everyone in a country on a given day. It prefers birds that are recorded there in this month.
    public static func birdOfTheDay(_ date: Date, country: String, calendar: Calendar = .current) -> Featured? {
        let c = calendar.dateComponents([.year, .month, .day], from: date), month = c.month ?? 1
        func level(_ f: Featured) -> Int { f.seen[country].map { Array($0) }.flatMap { $0.count == 12 ? $0[month - 1].wholeNumberValue : nil } ?? 0 }
        var pool = featured.filter { level($0) >= 2 }
        if pool.count < 8 { pool = featured.filter { level($0) >= 1 } }
        if pool.count < 8 { pool = featured }
        guard !pool.isEmpty else { return nil }
        // A step that shares no factor with the pool visits every bird before any of them returns.
        var step = 17; while gcd(step, pool.count) != 1 { step += 1 }
        let day = Int((calendar.startOfDay(for: date).timeIntervalSinceReferenceDate / 86_400).rounded())
        return pool[((day * step) % pool.count + pool.count) % pool.count]
    }
    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}

public struct Position: Codable, Hashable, Sendable {
    public var latitude, longitude: Double
    public init(latitude: Double, longitude: Double) { self.latitude = latitude; self.longitude = longitude }
    /// About a kilometre. The exact position is never kept.
    public var rounded: Position { Position(latitude: (latitude * 100).rounded() / 100, longitude: (longitude * 100).rounded() / 100) }
    public func kilometres(to o: Position) -> Double {
        let r = Double.pi / 180, a = pow(sin((o.latitude - latitude) * r / 2), 2) + cos(latitude * r) * cos(o.latitude * r) * pow(sin((o.longitude - longitude) * r / 2), 2)
        return 12_742 * asin(min(1, sqrt(a)))
    }
}
extension Hotspot { public var position: Position { Position(latitude: latitude, longitude: longitude) } }
