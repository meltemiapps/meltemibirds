// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import MeltemiCore
import SwiftUI
import XCTest
@testable import MeltemiBirds

/// Checks the finished app bundle, as it would be shipped. These tests run inside the app.
final class AppBundleTests: XCTestCase {
    private func strings(_ language: String, _ table: String) throws -> [String: String] {
        let url = try XCTUnwrap(Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: nil, localization: language), "\(table) is missing in \(language)")
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: String])
    }
    private func specifiers(_ s: String) -> [String] { s.matches(of: /%(?:\d+\$)?(lld|@|%)/).map { String($0.output.1) }.filter { $0 != "%" }.sorted() }

    func testEveryLanguageIsInTheApp() {
        XCTAssertEqual(Set(Bundle.main.localizations).subtracting(["Base"]), Set(Languages.supported))
        XCTAssertEqual(Languages.supported.prefix(2), ["el", "en"])
    }
    func testEveryTextIsTranslatedWithTheSamePlaceholders() throws {
        let keys = Set(try strings("el", "Localizable").keys)
        XCTAssertGreaterThan(keys.count, 150)
        for language in Languages.supported {
            let table = try strings(language, "Localizable")
            XCTAssertEqual(Set(table.keys), keys, language)
            for (key, value) in table {
                XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(language): \(key)")
                XCTAssertEqual(specifiers(value), specifiers(key), "\(language): \(key)")
            }
        }
    }
    func testTranslationsAreNotEnglish() throws {
        let english = try strings("en", "Localizable")
        for language in Languages.supported where language != "en" {
            let same = try strings(language, "Localizable").filter { english[$0.key] == $0.value }
            XCTAssertLessThan(same.count, 14, "\(language) repeats English: \(same.keys.sorted())")
        }
    }
    func testPermissionTextInEveryLanguage() throws {
        for language in Languages.supported { XCTAssertGreaterThan(try XCTUnwrap(strings(language, "InfoPlist")["NSLocationWhenInUseUsageDescription"], language).count, 40, language) }
    }
    func testTheShippedAppKeepsItsPrivacyPromises() {
        let report = PrivacyAudit.audit(bundle: Bundle.main.bundleURL)
        XCTAssertEqual(report.findings, []); XCTAssertTrue(report.passes)
        let info = Bundle.main.infoDictionary ?? [:]
        // No tracking prompt, no background activity, no exception to secure connections, one location permission only.
        for key in ["NSUserTrackingUsageDescription", "UIBackgroundModes", "NSAppTransportSecurity", "NSLocationAlwaysAndWhenInUseUsageDescription", "NSCameraUsageDescription", "NSMicrophoneUsageDescription"] { XCTAssertNil(info[key], key) }
        XCTAssertEqual(info["NSSupportsLiveActivities"] as? Bool, true)
    }
    func testExtensionsAndWatchAppAreInTheApp() {
        for p in ["PlugIns/MeltemiBirdsWidgets.appex", "Watch/MeltemiBirdsWatch.app/PlugIns/MeltemiBirdsWatchWidgets.appex", "Watch/MeltemiBirdsWatch.app/birds.db", "LICENSE", "NOTICE"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: p).path), p)
        }
    }
}

/// The bird database inside the app.
final class CatalogTests: XCTestCase {
    private var c: Catalog { get throws { try XCTUnwrap(Catalog.shared, "birds.db is missing") } }

    func testEverySpeciesOfTheWorld() throws {
        XCTAssertEqual(try c.total(), 11_227)
        let groups = try c.counts(); XCTAssertEqual(Set(groups.keys), Set(BirdGroup.allCases)); XCTAssertEqual(groups.values.reduce(0, +), 11_227)
        XCTAssertEqual(try c.species(.init(), language: "en").count, 11_227)
    }
    func testKingfisherInManyLanguages() throws {
        for (l, text) in [("el", "αλκυον"), ("en", "common kingfisher"), ("de", "eisvogel"), ("fr", "martin"), ("es", "martin pescador"), ("pt-PT", "guarda-rios"), ("nb", "isfugl"), ("en", "alcedo atthis")] {
            XCTAssertTrue(try c.species(.init(search: text), language: l).contains { $0.scientific == "Alcedo atthis" }, "\(l): \(text)")
        }
    }
    func testSearchTreatsSignsAsText() throws { for q in ["%", "_", "'", "\\", "\"; DROP TABLE species"] { XCTAssertEqual(try c.species(.init(search: q), language: "en").filter { !$0.name.contains("'") && !$0.name.contains("’") }.count, 0, q) } }
    func testFiltersWorkTogether() throws {
        let gr = try c.species(.init(country: "GR"), language: "el"); XCTAssertGreaterThan(gr.count, 300); XCTAssertLessThan(gr.count, 700)
        let may = try c.species(.init(country: "GR", month: 5), language: "el"); XCTAssertGreaterThan(may.count, 80); XCTAssertLessThan(may.count, gr.count)
        XCTAssertTrue(may.contains { $0.scientific == "Merops apiaster" }, "bee-eaters are in Greece in May")
        XCTAssertFalse(try c.species(.init(country: "GR", month: 1), language: "el").contains { $0.scientific == "Merops apiaster" }, "bee-eaters are in Africa in January")
        let owls = try c.species(.init(group: .owls, threatened: true), language: "en"); XCTAssertFalse(owls.isEmpty); XCTAssertTrue(owls.allSatisfy { $0.group == .owls && [.VU, .EN, .CR, .EW].contains($0.status) })
    }
    func testEveryPictureHasAnAuthorAndAFreeLicence() throws {
        let all = try c.species(.init(), language: "en"); let withPhoto = all.filter(\.hasPhoto)
        XCTAssertGreaterThan(withPhoto.count, 9_000)
        for s in withPhoto {
            let p = try XCTUnwrap(c.credits(s.id).first { $0.kind == .photo }, s.scientific)
            XCTAssertFalse(p.author.isEmpty, s.scientific); XCTAssertTrue(p.page.hasPrefix("https://commons.wikimedia.org/"), s.scientific)
            XCTAssertNotNil(p.license.range(of: "^(CC0|Public domain|PD|CC[ -]BY(-SA)?[ -]|No restrictions|Attribution)", options: [.regularExpression, .caseInsensitive]), "\(s.scientific): \(p.license)")
        }
        for s in withPhoto where s.id % 400 == 0 { XCTAssertNotNil(UIImage(data: try XCTUnwrap(c.photo(s.id))), s.scientific) }
    }
    func testSoundsAndVideosAreFiles() throws {
        let all = try c.species(.init(), language: "en")
        XCTAssertGreaterThan(all.filter(\.hasSound).count, 150); XCTAssertGreaterThan(all.filter(\.hasVideo).count, 20)
        for s in all where s.hasSound { XCTAssertNotNil(try c.sound(s.id), s.scientific) }
        for s in all where s.hasVideo { XCTAssertNotNil(try c.video(s.id), s.scientific) }
    }
    func testStoriesAndPlacesMatchTheDatabase() throws {
        for f in Library.featured { let s = try XCTUnwrap(c.species(f.id, language: "en"), f.scientific); XCTAssertEqual(s.scientific, f.scientific); XCTAssertTrue(s.hasPhoto, f.scientific); XCTAssertEqual(s.habitat, f.habitat, f.scientific) }
        for h in Library.hotspots { for b in h.birds { XCTAssertNotNil(try c.species(b, language: "en"), h.id) } }
    }
    func testArticlesFallBackToEnglish() throws {
        let k = try XCTUnwrap(c.species(.init(search: "alcedo atthis"), language: "en").first)
        XCTAssertEqual(try c.article(k.id, language: "el")?.language, "el"); XCTAssertGreaterThan(try XCTUnwrap(c.article(k.id, language: "en")).body.count, 100)
        XCTAssertFalse(try c.relatives(of: k, language: "en").isEmpty); XCTAssertEqual(try c.presence(k.id, in: "GR")?.tier != nil, true)
    }
}

/// Draws the widgets' and the Live Activity's data for many states, without the system's widget host.
@MainActor
final class StateTests: XCTestCase {
    func testEveryGroupHabitatAndMomentHasTextsInEveryLanguage() {
        let before = Lang.shared.choice; defer { Lang.shared.choice = before }
        for l in Languages.supported {
            Lang.shared.choice = l
            for g in BirdGroup.allCases { XCTAssertFalse(Texts.group(g).isEmpty, "\(l) \(g)") }
            for h in Habitat.allCases { XCTAssertFalse(Texts.habitat(h).isEmpty, "\(l) \(h)") }
            for m in SunClock.Moment.allCases { XCTAssertFalse(Texts.moment(m).isEmpty, "\(l) \(m)"); XCTAssertFalse(Texts.advice(m).isEmpty); XCTAssertNotNil(UIImage(systemName: Texts.symbol(m))) }
        }
    }
    func testOutingForTheLiveActivity() {
        let s = AppState.demo(now: .now); XCTAssertNotNil(s.outing); XCTAssertFalse(s.outingSightings.isEmpty); XCTAssertFalse(s.favourites.isEmpty)
    }
}
