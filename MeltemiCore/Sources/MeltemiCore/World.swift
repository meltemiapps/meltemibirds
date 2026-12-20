// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

/// Country outlines from Natural Earth (public domain), used for the map and to find the country of a position without asking any server.
public struct Country: Codable, Sendable, Identifiable {
    public let id: String
    public let latitude, longitude: Double          // a point for the country, near its capital or middle
    /// Rings of longitude and latitude in hundredths of a degree: x0, y0, x1, y1 ...
    public let rings: [[Int]]
    public var position: Position { Position(latitude: latitude, longitude: longitude) }
}

public enum World {
    public static let countries: [Country] = Bundle.module.url(forResource: "world", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([Country].self, from: $0) } ?? []
    public static func country(_ id: String) -> Country? { countries.first { $0.id == id } }

    /// The country that contains the position. Small islands are missing from the outlines, so the nearest coast within 150 km counts too.
    public static func country(at p: Position) -> String? {
        let x = p.longitude * 100, y = p.latitude * 100
        if let hit = countries.first(where: { $0.rings.contains { inside($0, x, y) } }) { return hit.id }
        let squeeze = cos(p.latitude * .pi / 180)
        var best: (String, Double)?
        for c in countries { for r in c.rings { for i in stride(from: 0, to: r.count - 1, by: 2) {
            let d = hypot((Double(r[i]) - x) * squeeze, Double(r[i + 1]) - y)
            if d < best?.1 ?? 135 { best = (c.id, d) }
        } } }
        return best?.0
    }
    private static func inside(_ r: [Int], _ x: Double, _ y: Double) -> Bool {
        var odd = false, j = r.count - 2
        for i in stride(from: 0, to: r.count - 1, by: 2) {
            let xi = Double(r[i]), yi = Double(r[i + 1]), xj = Double(r[j]), yj = Double(r[j + 1])
            if (yi > y) != (yj > y), x < (xj - xi) * (y - yi) / (yj - yi) + xi { odd.toggle() }
            j = i
        }
        return odd
    }
}
