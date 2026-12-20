// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation

public struct DayWeather: Codable, Equatable, Sendable {
    public var day: Date
    public var high, low, windKnots, cloud, rain: Double         // °C, knots, 0...1, mm in daylight
    public init(day: Date, high: Double, low: Double, windKnots: Double, cloud: Double, rain: Double) { self.day = day; self.high = high; self.low = low; self.windKnots = windKnots; self.cloud = cloud; self.rain = rain }
    public var beaufort: Int { [1, 4, 7, 11, 17, 22, 28, 34, 41, 48, 56, 64].firstIndex { windKnots < $0 } ?? 12 }

    public enum Advice: String, Sendable { case good, shelter, afterRain, wet, heat, cold }
    /// This app's own rule of thumb for birdwatching, not a scientific index.
    public var score: Int {
        let wind = max(0, 1 - max(0, windKnots - 6) / 22), dry = max(0, 1 - rain / 8), comfort = high > 33 ? max(0, 1 - (high - 33) / 8) : high < 0 ? max(0.3, 1 + high / 20) : 1
        return Int((100 * (0.45 * wind + 0.4 * dry + 0.15 * comfort)).rounded())
    }
    public var advice: Advice {
        if rain > 4 { return .wet }; if windKnots > 16 { return .shelter }; if high > 33 { return .heat }; if rain > 0.5 { return .afterRain }; if high < 2 { return .cold }
        return .good
    }
}

/// The only network request in the app: the public forecast of the Norwegian Meteorological Institute (CC BY 4.0).
/// It is off until the person turns it on, goes straight to api.met.no and carries only a rounded position.
public struct ForecastClient: Sendable {
    public static let host = "api.met.no"
    public enum Failure: Error, Equatable { case badResponse(Int), unreadable }
    private let fetch: @Sendable (URLRequest) async throws -> (Data, Int)
    public init(fetch: @escaping @Sendable (URLRequest) async throws -> (Data, Int) = Self.direct) { self.fetch = fetch }

    /// No cookies, no cache on disk and no credentials.
    public static let direct: @Sendable (URLRequest) async throws -> (Data, Int) = { request in
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
    public static func request(for p: Position) -> URLRequest {
        var c = URLComponents(); c.scheme = "https"; c.host = host; c.path = "/weatherapi/locationforecast/2.0/compact"
        let round = { (v: Double) in String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), v) }
        c.queryItems = [URLQueryItem(name: "lat", value: round(p.latitude)), URLQueryItem(name: "lon", value: round(p.longitude))]
        var r = URLRequest(url: c.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        r.setValue("MeltemiBirds/1.0 https://www.meltemiapps.co.uk", forHTTPHeaderField: "User-Agent")     // MET Norway asks apps to name themselves
        r.httpShouldHandleCookies = false
        return r
    }
    public func days(for p: Position, calendar: Calendar) async throws -> [DayWeather] {
        let (data, status) = try await fetch(Self.request(for: p))
        guard (200..<300).contains(status) else { throw Failure.badResponse(status) }
        return try Self.parse(data, calendar: calendar)
    }

    private struct Reply: Decodable {
        struct Properties: Decodable { var timeseries: [Step] }
        struct Step: Decodable { var time: Date; var data: Values }
        struct Values: Decodable { var instant: Instant; var next_1_hours: Next?; var next_6_hours: Next? }
        struct Instant: Decodable { var details: Details }
        struct Next: Decodable { var details: Rain? }
        struct Rain: Decodable { var precipitation_amount: Double? }
        struct Details: Decodable { var air_temperature: Double?, cloud_area_fraction: Double?, wind_speed: Double? }
        var properties: Properties
    }
    public static func parse(_ data: Data, calendar: Calendar) throws -> [DayWeather] {
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        guard let reply = try? decoder.decode(Reply.self, from: data) else { throw Failure.unreadable }
        return Dictionary(grouping: reply.properties.timeseries) { calendar.startOfDay(for: $0.time) }.compactMap { day, steps in
            let light = steps.filter { (6...20).contains(calendar.component(.hour, from: $0.time)) }
            func mean(_ key: KeyPath<Reply.Details, Double?>) -> Double? { let v = light.compactMap { $0.data.instant.details[keyPath: key] }; return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }
            let t = steps.compactMap(\.data.instant.details.air_temperature)
            guard light.count >= 2, let high = t.max(), let low = t.min(), let wind = mean(\.wind_speed), let cloud = mean(\.cloud_area_fraction) else { return nil }
            let rain = light.reduce(0.0) { $0 + ($1.data.next_1_hours?.details?.precipitation_amount ?? $1.data.next_6_hours?.details?.precipitation_amount ?? 0) }
            return DayWeather(day: day, high: high, low: low, windKnots: wind * 1.943844, cloud: cloud / 100, rain: rain)
        }
        .sorted { $0.day < $1.day }
    }
}
