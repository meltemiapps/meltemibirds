// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

/// Sunrise and sunset worked out on the device (NOAA's general solar equations), and the hours when birds are most active.
public struct SunClock: Sendable {
    public enum Light: Sendable, Equatable { case rises(Date, Date), alwaysUp, alwaysDown }
    public enum Moment: String, Sendable, CaseIterable { case dawn, morning, midday, evening, night }
    public struct Window: Sendable, Equatable { public let moment: Moment; public let start, end: Date }

    public let position: Position
    public init(_ position: Position) { self.position = position }

    public func light(on date: Date, calendar: Calendar) -> Light {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        var utc = Calendar(identifier: .gregorian); utc.timeZone = .gmt
        let midnight = utc.startOfDay(for: noon), n = Double(utc.ordinality(of: .day, in: .year, for: noon) ?? 1)
        let g = 2 * Double.pi / 365 * (n - 1), lat = position.latitude * .pi / 180
        let eq = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
        let dec = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
        let h = cos(90.833 * .pi / 180) / (cos(lat) * cos(dec)) - tan(lat) * tan(dec)
        if h < -1 { return .alwaysUp }; if h > 1 { return .alwaysDown }
        let half = acos(h) * 180 / .pi * 4, middle = 720 - 4 * position.longitude - eq
        return .rises(midnight + (middle - half) * 60, midnight + (middle + half) * 60)
    }

    /// The good hours of a day: from half an hour before sunrise for two and a half hours, and the last hour and a half of light.
    public func windows(on date: Date, calendar: Calendar) -> [Window] {
        guard case .rises(let up, let down) = light(on: date, calendar: calendar) else { return [] }
        let dawnEnd = min(up + 7200, down), duskStart = max(down - 5400, dawnEnd)
        return [Window(moment: .dawn, start: up - 1800, end: dawnEnd), Window(moment: .evening, start: duskStart, end: max(down + 900, duskStart))]
    }
    /// The window that is open now, or the next one.
    public func next(after date: Date, calendar: Calendar) -> Window? {
        (0...2).lazy.compactMap { calendar.date(byAdding: .day, value: $0, to: date) }.flatMap { windows(on: $0, calendar: calendar) }.first { $0.end > date }
    }
    public func moment(at date: Date, calendar: Calendar) -> Moment {
        switch light(on: date, calendar: calendar) {
        case .alwaysUp: return .midday
        case .alwaysDown: return .night
        case .rises(let up, let down):
            if date < up - 1800 || date > down + 900 { return .night }
            if date < up + 1800 { return .dawn }
            if date < up + 10_800 { return .morning }
            return date > down - 5400 ? .evening : .midday
        }
    }
}
