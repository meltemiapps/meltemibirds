// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltemi Apps Ltd
import XCTest

/// Looks at what the app puts outside its own window: the Live Activity and the widgets in the system's gallery.
@MainActor
final class WidgetTests: XCTestCase {
    private let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() async throws { continueAfterFailure = false }
    private func shot(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }

    func testLiveActivityAppearsOutsideTheApp() throws {
        let app = XCUIApplication(); app.launchArguments = ["-uitest", "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]; app.launch()
        if app.tabBars.firstMatch.waitForExistence(timeout: 5) { app.tabBars.buttons.element(boundBy: 3).tap() } else {
            let row = app.descendants(matching: .any)["go-journal"].firstMatch
            if !row.waitForExistence(timeout: 3) { app.navigationBars.buttons.firstMatch.tap() }
            row.tap()
        }
        let start = app.descendants(matching: .any)["outing-start"].firstMatch; XCTAssertTrue(start.waitForExistence(timeout: 10)); start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["outing-stop"].firstMatch.waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home); sleep(6); shot("island")
        // Notification Centre shows the same banner as the Lock Screen.
        board.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.001)).press(forDuration: 0.1, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        let banner = board.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Greece'")).firstMatch
        let seen = banner.waitForExistence(timeout: 150)          // a simulator that has just booted can draw it late
        shot("live-activity"); XCUIDevice.shared.press(.home)
        app.activate(); let stop = app.descendants(matching: .any)["outing-stop"].firstMatch
        if stop.waitForExistence(timeout: 10) { stop.tap() }
        XCTAssertTrue(seen)
    }
    func testWidgetsAreInTheGallery() throws {
        XCUIApplication().launch()                      // a first launch registers the widgets
        XCUIDevice.shared.press(.home); sleep(1); XCUIDevice.shared.press(.home); sleep(1)
        board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        let edit = board.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "The Home Screen did not enter editing"); edit.tap()
        let add = board.buttons["Add Widget"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5)); add.tap()
        let search = board.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("Meltemi"); sleep(2); shot("gallery")
        let row = board.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Meltemi Birds' AND elementType != %d", XCUIElement.ElementType.searchField.rawValue)).allElementsBoundByIndex.last { $0.isHittable }
        try XCTUnwrap(row).tap(); sleep(4)
        for n in 1...5 { shot("widget-\(n)"); board.swipeLeft(); sleep(2) }
        XCUIDevice.shared.press(.home)
    }
}
