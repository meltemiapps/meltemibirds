// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import Foundation
import XCTest
@testable import MeltemiCore

final class CoreTests: XCTestCase {
    private let athens = Position(latitude: 37.98, longitude: 23.73)
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }
    private func date(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    // MARK: Languages
    func testDeviceLanguageIsUsedWhenSupported() {
        XCTAssertEqual(Languages.supported.count, 36)
        XCTAssertEqual(Set(Languages.supported).count, 36)
        for (device, app) in [("el-GR", "el"), ("en-GB", "en"), ("de-AT", "de"), ("pt-BR", "pt-PT"), ("pt-PT", "pt-PT"), ("no", "nb"), ("nn-NO", "nb"), ("sr-Latn-RS", "sr"), ("cy-GB", "cy")] {
            XCTAssertEqual(Languages.resolve(preferred: [device]), app, device)
        }
    }
    func testUnsupportedLanguagesFallBack() {
        XCTAssertEqual(Languages.resolve(preferred: ["ja", "zh-Hans"]), "en")
        XCTAssertEqual(Languages.resolve(preferred: ["ja"], fallback: "el"), "el")
        XCTAssertEqual(Languages.resolve(preferred: ["ja", "fr-CA"]), "fr")
        XCTAssertEqual(Languages.resolve(preferred: [], fallback: "xx"), "en")
    }
    func testSearchIgnoresAccentsAndFinalSigma() {
        XCTAssertEqual(Languages.fold("Αλκυόνη"), Languages.fold("αλκυονη"))
        XCTAssertEqual(Languages.fold("ΣΠΟΥΡΓΙΤΗΣ"), Languages.fold("σπουργίτης"))
        XCTAssertEqual(Languages.fold("Übersee"), "ubersee")
    }

    // MARK: Light
    func testSunriseInAthensAtTheSolstice() {
        guard case .rises(let up, let down) = SunClock(athens).light(on: date("2026-12-21T10:00:00Z"), calendar: utc) else { return XCTFail("the sun rises in Athens") }
        XCTAssertEqual(up.timeIntervalSince(date("2026-12-21T05:37:00Z")), 0, accuracy: 180)
        XCTAssertEqual(down.timeIntervalSince(date("2026-12-21T15:09:00Z")), 0, accuracy: 180)
    }
    func testPolarDayAndNight() {
        let north = SunClock(Position(latitude: 78.2, longitude: 15.6))
        XCTAssertEqual(north.light(on: date("2026-06-21T12:00:00Z"), calendar: utc), .alwaysUp)
        XCTAssertEqual(north.light(on: date("2026-12-21T12:00:00Z"), calendar: utc), .alwaysDown)
        XCTAssertEqual(north.windows(on: date("2026-12-21T12:00:00Z"), calendar: utc), [])
        XCTAssertNil(north.next(after: date("2026-12-21T12:00:00Z"), calendar: utc))
    }
    func testWindowsAreInOrderEverywhere() {
        for lat in stride(from: -66.0, through: 66, by: 11) { for month in 1...12 {
            let d = utc.date(from: DateComponents(year: 2026, month: month, day: 21, hour: 12))!, w = SunClock(Position(latitude: lat, longitude: 20)).windows(on: d, calendar: utc)
            for x in w { XCTAssertLessThanOrEqual(x.start, x.end, "\(lat) \(month)") }
            if w.count == 2 { XCTAssertLessThanOrEqual(w[0].end, w[1].start, "\(lat) \(month)") }
        } }
    }
    func testNextWindowAndMoments() throws {
        let sun = SunClock(athens)
        let noon = date("2026-05-10T10:00:00Z"), night = date("2026-05-10T22:00:00Z")
        XCTAssertEqual(try XCTUnwrap(sun.next(after: noon, calendar: utc)).moment, .evening)
        XCTAssertEqual(try XCTUnwrap(sun.next(after: night, calendar: utc)).moment, .dawn)
        XCTAssertEqual(sun.moment(at: noon, calendar: utc), .midday)
        XCTAssertEqual(sun.moment(at: night, calendar: utc), .night)
        XCTAssertEqual(sun.moment(at: date("2026-05-10T03:20:00Z"), calendar: utc), .dawn)
    }

    // MARK: Countries
    func testCountryOfAPosition() {
        XCTAssertGreaterThan(World.countries.count, 200)
        for (lat, lon, c) in [(37.98, 23.73, "GR"), (51.5, -0.12, "GB"), (36.43, 28.22, "GR"), (35.17, 33.36, "CY"), (40.42, -3.70, "ES"), (-1.29, 36.82, "KE"), (-33.87, 151.21, "AU"), (36.39, 25.46, "GR")] {
            XCTAssertEqual(World.country(at: Position(latitude: lat, longitude: lon)), c, "\(lat), \(lon)")
        }
        XCTAssertNil(World.country(at: Position(latitude: -40, longitude: -130)))
    }
    func testPositionIsRounded() {
        XCTAssertEqual(Position(latitude: 37.98765, longitude: 23.72341).rounded, Position(latitude: 37.99, longitude: 23.72))
        XCTAssertEqual(athens.kilometres(to: Position(latitude: 40.64, longitude: 22.94)), 303, accuracy: 5)
    }

    // MARK: Stories and places
    func testEveryStoryIsComplete() {
        XCTAssertGreaterThanOrEqual(Library.featured.count, 50)
        XCTAssertEqual(Set(Library.featured.map(\.id)).count, Library.featured.count)
        for f in Library.featured {
            for l in ["en", "el"] { XCTAssertGreaterThan(f.story[l]?.count ?? 0, 80, "\(f.scientific) \(l)"); XCTAssertFalse(f.names[l]?.isEmpty ?? true, "\(f.scientific) \(l)") }
            XCTAssertNotNil(Library.photo(f.id), "no photo: \(f.scientific)")
            XCTAssertNotNil(f.story["el"]?.range(of: "\\p{Greek}", options: .regularExpression), f.scientific)
            for s in f.seen.values { XCTAssertEqual(s.count, 12) }
        }
    }
    func testEveryPlaceIsComplete() {
        XCTAssertGreaterThanOrEqual(Library.hotspots.count, 60)
        XCTAssertEqual(Set(Library.hotspots.map(\.id)).count, Library.hotspots.count)
        for h in Library.hotspots {
            XCTAssertFalse(h.birds.isEmpty, h.id); XCTAssertFalse(h.months.isEmpty, h.id); XCTAssertTrue(h.months.allSatisfy((1...12).contains), h.id)
            XCTAssertFalse(h.title("el").isEmpty, h.id); XCTAssertFalse(h.title("de").isEmpty, h.id)
            // The outlines are simplified, so a place close to a border counts for both sides.
            let around = [(0.0, 0.0), (0.12, 0), (-0.12, 0), (0, 0.16), (0, -0.16)].map { World.country(at: Position(latitude: h.latitude + $0.0, longitude: h.longitude + $0.1)) }
            XCTAssertTrue(around.contains(h.country), "\(h.id) lies in another country")
        }
        XCTAssertEqual(Library.nearest(to: athens, count: 3).count, 3)
        XCTAssertEqual(Library.nearest(to: athens, count: 1).first?.country, "GR")
    }
    func testBirdOfTheDayIsStableAndChanges() throws {
        let d = date("2026-05-10T06:00:00Z"), a = try XCTUnwrap(Library.birdOfTheDay(d, country: "GR", calendar: utc))
        XCTAssertEqual(a.id, Library.birdOfTheDay(d + 50_000, country: "GR", calendar: utc)?.id)
        let week = (0..<7).compactMap { Library.birdOfTheDay(d + Double($0) * 86_400, country: "GR", calendar: utc)?.id }
        XCTAssertEqual(Set(week).count, 7)
        for c in ["GB", "AU", "BR", "ZZ"] { XCTAssertNotNil(Library.birdOfTheDay(d, country: c, calendar: utc), c) }
    }
    func testMonthsArePackedInTwoBits() {
        let p = Presence(tier: .common, packed: 3 | 2 << 2 | 1 << 22)
        XCTAssertEqual(p.months, [3, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
        XCTAssertEqual(p.level(1), 3); XCTAssertEqual(p.level(12), 1); XCTAssertEqual(p.level(13), 3)
    }

    // MARK: Journal
    func testOutingAddsToACount() {
        let start = date("2026-05-10T06:00:00Z"); var s = AppState(country: "GR"); s.outing = Outing(start: start, place: "GR")
        s.record(Sighting(species: 1, scientific: "A a", date: start + 60, country: "GR")); s.record(Sighting(species: 1, scientific: "A a", date: start + 90, country: "GR")); s.record(Sighting(species: 2, scientific: "B b", date: start + 95, country: "GR"))
        XCTAssertEqual(s.sightings.map(\.count), [2, 1]); XCTAssertEqual(s.lifeList, [1, 2]); XCTAssertEqual(s.outingSightings.count, 2)
        s.outing = nil; s.record(Sighting(species: 1, scientific: "A a", date: start + 900, country: "GR"))
        XCTAssertEqual(s.sightings.count, 3); XCTAssertEqual(s.lifeList.count, 2)
    }
    func testMergeKeepsEachSightingOnce() {
        let a = Sighting(species: 1, scientific: "A a", country: "GR"), b = Sighting(species: 2, scientific: "B b", country: "GR"); var s = AppState(country: "GR")
        s.merge([a, b]); s.merge([b]); XCTAssertEqual(s.sightings.count, 2)
    }
    func testTableExportIsSafe() {
        var s = AppState(country: "GR"); s.record(Sighting(species: 1, scientific: "A a", date: date("2026-05-10T06:00:00Z"), country: "GR", note: "=1+1 \"x\", y"))
        let csv = s.csv { _ in "Αλκυόνη" }
        XCTAssertTrue(csv.hasPrefix("date,name,scientific_name,count,country,note\r\n")); XCTAssertTrue(csv.contains("\"'=1+1 \"\"x\"\", y\"")); XCTAssertTrue(csv.contains("\"Αλκυόνη\""))
    }
    func testStateIsSavedAndADamagedFileIsKept() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), store = Store(folder: folder); defer { try? FileManager.default.removeItem(at: folder) }
        var s = AppState(country: "FR"); s.favourites = [5]; s.move(to: "IT", position: Position(latitude: 41.90278, longitude: 12.49636))
        try store.save(s); XCTAssertEqual(store.load(), s); XCTAssertEqual(s.position?.latitude, 41.9)
        try Data("not json".utf8).write(to: folder.appending(path: "state.json"))
        XCTAssertEqual(store.load().sightings, [])
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appending(path: "state-unreadable.json").path))
    }
    func testFirstCountryComesFromTheRegion() { XCTAssertEqual(AppState.initial("PT"), "PT"); XCTAssertEqual(AppState.initial(nil), "GR"); XCTAssertEqual(AppState.initial("001"), "GR") }

    // MARK: Weather
    func testForecastRequestCarriesOnlyARoundedPosition() throws {
        let r = ForecastClient.request(for: Position(latitude: 37.98765, longitude: 23.72341)), u = try XCTUnwrap(r.url)
        XCTAssertEqual(u.scheme, "https"); XCTAssertEqual(u.host(), "api.met.no"); XCTAssertEqual(u.query(), "lat=37.99&lon=23.72"); XCTAssertFalse(r.httpShouldHandleCookies)
    }
    func testForecastIsReadPerDay() async throws {
        let steps = [6, 9, 12, 15].map { #"{"time":"2026-05-10T\#(String(format: "%02d", $0)):00:00Z","data":{"instant":{"details":{"air_temperature":\#($0 + 10),"cloud_area_fraction":50,"wind_speed":5}},"next_1_hours":{"details":{"precipitation_amount":0.5}}}}"# }
        let body = Data(#"{"properties":{"timeseries":[\#(steps.joined(separator: ","))]}}"#.utf8)
        let days = try await ForecastClient { _ in (body, 200) }.days(for: athens, calendar: utc)
        XCTAssertEqual(days.count, 1); XCTAssertEqual(days[0].high, 25); XCTAssertEqual(days[0].low, 16); XCTAssertEqual(days[0].rain, 2); XCTAssertEqual(days[0].cloud, 0.5); XCTAssertEqual(days[0].beaufort, 3)
        do { _ = try await ForecastClient { _ in (body, 403) }.days(for: athens, calendar: utc); XCTFail("403 must fail") } catch { XCTAssertEqual(error as? ForecastClient.Failure, .badResponse(403)) }
        do { _ = try await ForecastClient { _ in (Data("x".utf8), 200) }.days(for: athens, calendar: utc); XCTFail("bad data must fail") } catch { XCTAssertEqual(error as? ForecastClient.Failure, .unreadable) }
    }
    func testWeatherAdvice() {
        func w(_ high: Double, _ wind: Double, _ rain: Double) -> DayWeather { DayWeather(day: .now, high: high, low: high - 5, windKnots: wind, cloud: 0, rain: rain) }
        XCTAssertEqual(w(20, 4, 0).advice, .good); XCTAssertEqual(w(20, 4, 0).score, 100); XCTAssertEqual(w(20, 4, 9).advice, .wet); XCTAssertEqual(w(20, 25, 0).advice, .shelter)
        XCTAssertEqual(w(38, 4, 0).advice, .heat); XCTAssertEqual(w(-3, 4, 0).advice, .cold); XCTAssertEqual(w(20, 4, 1).advice, .afterRain)
        XCTAssertLessThan(w(20, 30, 10).score, w(20, 10, 1).score)
    }

    // MARK: Privacy
    func testPrivacyCheckFindsForbiddenCode() {
        XCTAssertEqual(PrivacyAudit.scan(Data(("xx Fire" + "base").utf8) + Data("Analytics yy".utf8), file: "a").count, 1)
        XCTAssertEqual(PrivacyAudit.scan(Data("plain text".utf8), file: "a"), [])
        XCTAssertFalse(PrivacyAudit.audit(bundle: FileManager.default.temporaryDirectory.appending(path: "missing")).passes)
        XCTAssertTrue(PrivacyAudit.isGPL3("GNU GENERAL PUBLIC LICENSE\n Version 3, 29 June 2007")); XCTAssertFalse(PrivacyAudit.isGPL3("MIT License"))
    }
}
