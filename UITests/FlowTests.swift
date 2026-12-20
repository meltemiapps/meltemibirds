// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import XCTest

@MainActor
final class FlowTests: XCTestCase {
    private var app: XCUIApplication!
    private let sections = ["today", "birds", "places", "journal", "settings"]

    override func setUp() async throws { continueAfterFailure = false }

    /// Starts from clean data in Greece, on a spring morning unless another date is given.
    private func launch(_ language: String = "en", now: String = "2026-05-10T07:00:00Z", more: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-now", now, "-AppleLanguages", "(\(language))", "-AppleLocale", language] + more
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
    }
    private func id(_ name: String) -> XCUIElement { app.descendants(matching: .any)[name].firstMatch }
    private func see(_ e: XCUIElement, _ message: String = "", line: UInt = #line) { XCTAssertTrue(e.waitForExistence(timeout: 15), "\(e) \(message)", line: line) }

    /// Tabs on iPhone, sidebar on iPad.
    private func go(_ section: String) {
        let row = id("go-\(section)")
        if app.tabBars.firstMatch.waitForExistence(timeout: 3) { app.tabBars.buttons.element(boundBy: sections.firstIndex(of: section)!).tap() }
        else {
            if !row.waitForExistence(timeout: 3) { back() }
            see(row); row.tap()
        }
    }
    /// On iPad the first button of the bars opens the sidebar, so the back button is looked up by its name.
    private func back() { let b = app.buttons["BackButton"].firstMatch; (b.waitForExistence(timeout: 2) ? b : app.navigationBars.buttons.firstMatch).tap() }
    /// Scrolls until the element can be tapped, then taps it.
    private func tap(_ name: String, line: UInt = #line) {
        let e = id(name)
        _ = e.waitForExistence(timeout: 4)
        for _ in 0..<14 where !(e.exists && e.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.exists && e.isHittable, "\(name) cannot be tapped", line: line)
        e.tap()
    }
    private func shot(_ name: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
    private func search(_ text: String) { let f = app.searchFields.firstMatch; see(f); f.tap(); f.typeText(text) }
    private func openBird(_ text: String, _ name: String) {
        go("birds"); search(text)
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'bird-' AND label CONTAINS %@", name)).firstMatch
        see(row); row.tap(); see(id("bird-name")); XCTAssertEqual(id("bird-name").label, name)
    }

    func testTodayShowsABirdTheLightAndTheBirdsAround() {
        launch(); see(id("bird-of-the-day")); see(id("best-light")); XCTAssertTrue(id("choose-place").label.contains("Greece")); shot("today")
        tap("see-all"); see(id("list-count"))
    }
    func testEverySectionOpens() { launch(); for s in sections { go(s); sleep(1); shot(s) } }

    func testSearchFindsABirdInGreekWithoutAccents() { launch("el"); openBird("αλκυονη", "Αλκυόνη"); see(id("story")); shot("el-bird") }

    func testBirdPageHasStoryPresenceAndJournalButton() {
        launch(); openBird("common kingfisher", "Common Kingfisher")
        see(id("story")); tap("log"); tap("favourite"); go("journal"); see(id("life-list")); XCTAssertTrue(id("life-list").label.contains("1"))
        XCTAssertFalse(id("journal-empty").exists); shot("journal-one")
        tap("delete-sighting"); see(id("journal-empty"))
    }
    func testGroupsAndFilters() { launch(); go("birds"); see(id("species-count")); XCTAssertTrue(id("species-count").label.contains("11,227"), id("species-count").label); tap("group-owls"); see(id("list-count")); see(id("filters")); shot("owls") }

    func testPlacesOpenWithTheirBirds() { launch(); go("places"); tap("spot-kerkini"); see(app.staticTexts["Best months"]); shot("spot"); back(); tap("habitat-wetland"); shot("wetland") }

    func testChoosingACountryChangesTheBirds() {
        launch(); see(id("choose-place")); id("choose-place").tap()
        search("Portugal"); see(id("country-PT")); id("country-PT").tap()
        let chosen = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'choose-place' AND label CONTAINS 'Portugal'")).firstMatch
        see(chosen)
    }
    func testDeviceLanguageIsUsedWhenSupported() {
        for (language, text) in [("en", "Meltemi Birds collects nothing."), ("el", "Το Meltemi Birds δεν συλλέγει τίποτα."), ("fr", "Meltemi Birds ne collecte rien."), ("de", "Meltemi Birds sammelt nichts."), ("it", "Meltemi Birds non raccoglie nulla."), ("sv", "Meltemi Birds samlar inte in något."), ("nl", "Meltemi Birds verzamelt niets.")] {
            launch(language); go("settings"); tap("privacy"); see(id("collects-nothing")); XCTAssertEqual(id("collects-nothing").label, text, language)
            app.terminate()
        }
    }
    func testUnsupportedLanguageFallsBack() { launch("ja"); go("settings"); tap("privacy"); see(id("collects-nothing")); XCTAssertEqual(id("collects-nothing").label, "Meltemi Birds collects nothing.") }

    func testLanguageCanBeChangedInTheApp() {
        launch(); go("settings"); see(id("language")); id("language").tap()
        let greek = app.buttons["Ελληνικά"].firstMatch
        see(greek); greek.tap(); see(app.navigationBars["Ρυθμίσεις"]); shot("settings-greek")
    }
    func testPrivacyScreenPassesItsOwnCheck() { launch(); go("settings"); tap("privacy"); XCTAssertTrue(id("audit-passed").waitForExistence(timeout: 90)); shot("privacy") }
    func testLicenceScreen() { launch(); go("settings"); tap("license"); see(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'GNU GENERAL PUBLIC LICENSE'")).firstMatch) }
    func testForecastIsOffAtFirst() { launch(); go("settings"); let t = app.switches["forecast-toggle"].firstMatch; see(t); XCTAssertEqual(t.value as? String, "0") }

    func testOutingCountsBirds() {
        launch(); go("journal"); tap("outing-start"); see(id("outing-species")); XCTAssertTrue(id("outing-species").label.contains("0"))
        openBird("common kingfisher", "Common Kingfisher"); tap("log"); go("journal"); XCTAssertTrue(id("outing-species").label.contains("1")); shot("outing"); tap("outing-stop"); see(id("outing-start"))
    }
    func testLargestTextKeepsEverySectionUsable() {
        launch(more: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        for s in sections { go(s); sleep(1); shot("large-\(s)") }
    }
    /// Sample content in both main languages. scripts/store-shots.sh uses these pictures for the App Store.
    func testSampleContentInGreekAndEnglish() {
        for (l, text, name) in [("el", "αλκυονη", "Αλκυόνη"), ("en", "common kingfisher", "Common Kingfisher")] {
            launch(l, more: ["-demo"]); for s in sections { go(s); sleep(2); shot("\(l)-\(s)") }
            openBird(text, name); sleep(1); shot("\(l)-bird")
        }
    }
}
