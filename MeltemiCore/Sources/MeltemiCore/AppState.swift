// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

public struct Sighting: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var species: Int
    public var scientific: String
    public var date: Date
    public var count = 1
    public var country: String
    public var note = ""
    public init(species: Int, scientific: String, date: Date = .now, count: Int = 1, country: String, note: String = "") { self.species = species; self.scientific = scientific; self.date = date; self.count = count; self.country = country; self.note = note }
}

public struct Outing: Codable, Equatable, Sendable { public var start: Date; public var place: String; public init(start: Date, place: String) { self.start = start; self.place = place } }

/// Everything the app remembers. It stays on the person's own devices.
public struct AppState: Codable, Equatable, Sendable {
    public var country: String
    /// Only set when the person asks for it, and rounded to about a kilometre.
    public var position: Position?
    public var sightings: [Sighting] = []
    public var favourites: Set<Int> = []
    public var outing: Outing?
    public var usesForecast = false
    public var forecast: [DayWeather] = []
    public var forecastDate: Date?
    public var haptics = true

    public init(country: String = Self.initial(Locale.current.region?.identifier)) { self.country = country }
    public static func initial(_ region: String?) -> String { region.flatMap { World.country($0)?.id } ?? "GR" }

    public var here: Position { position ?? World.country(country)?.position ?? Position(latitude: 37.98, longitude: 23.73) }
    public mutating func move(to c: String, position p: Position? = nil) { country = c; position = p?.rounded; forecast = []; forecastDate = nil }
    public func weather(on date: Date, calendar: Calendar = .current) -> DayWeather? { forecast.first { calendar.isDate($0.day, inSameDayAs: date) } }

    public var lifeList: Set<Int> { Set(sightings.map(\.species)) }
    public var outingSightings: [Sighting] { outing.map { o in sightings.filter { $0.date >= o.start } } ?? [] }
    public mutating func record(_ s: Sighting) {
        // A second tap on the same bird during an outing adds to its count.
        if let o = outing, let i = sightings.lastIndex(where: { $0.species == s.species && $0.date >= o.start && $0.note == s.note }) { sightings[i].count += s.count } else { sightings.append(s) }
    }
    /// Joins what the watch logged with what the iPhone has.
    public mutating func merge(_ other: [Sighting]) { for s in other where !sightings.contains(where: { $0.id == s.id }) { sightings.append(s) } }

    public func csv(name: (Sighting) -> String) -> String {
        func cell(_ s: String) -> String {
            // A leading sign would make a spreadsheet run the text as a formula.
            let safe = s.first.map { "=+-@\t\r".contains($0) } == true ? "'" + s : s
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return (["date,name,scientific_name,count,country,note"] + sightings.sorted { $0.date < $1.date }.map { [$0.date.formatted(.iso8601), name($0), $0.scientific, "\($0.count)", $0.country, $0.note].map(cell).joined(separator: ",") }).joined(separator: "\r\n") + "\r\n"
    }
}

/// One JSON file in the App Group folder, read by the app and its widgets.
public struct Store: Sendable {
    public let folder: URL
    public init(folder: URL) { self.folder = folder }
    private var file: URL { folder.appending(path: "state.json") }

    public func load() -> AppState {
        guard let data = try? Data(contentsOf: file) else { return AppState() }
        if let state = try? JSONDecoder().decode(AppState.self, from: data) { return state }
        // Keep an unreadable file next to the new one instead of overwriting it.
        let kept = folder.appending(path: "state-unreadable.json")
        try? FileManager.default.removeItem(at: kept); try? FileManager.default.copyItem(at: file, to: kept)
        return AppState()
    }
    public func save(_ state: AppState) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(macOS)
        try JSONEncoder().encode(state).write(to: file, options: .atomic)
        #else
        // Widgets on the Lock Screen read this file while the phone is locked.
        try JSONEncoder().encode(state).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #endif
    }
}
