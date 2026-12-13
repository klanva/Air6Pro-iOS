import XCTest

@MainActor
final class Air6ProUITests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(_ mode: String) {
        continueAfterFailure = false
        app.launchEnvironment["AIR6PRO_PREVIEW"] = mode
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testAllAir6ProScreensAndSheets() {
        launch("preview")
        let scanner = app.buttons["buds.scanner"].firstMatch
        XCTAssertTrue(scanner.waitForExistence(timeout: 12))
        capture("01-buds-home")

        // Scroll slightly to show Multipoint & Quick Actions cleanly too
        let list = app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch
        if list.exists {
            list.swipeUp()
            sleep(1)
            capture("02-buds-home-multipoint")
            list.swipeDown()
        }

        // Audio tab
        app.tabBars.buttons["Звук"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Звук"].waitForExistence(timeout: 6))
        capture("03-buds-audio")

        // Gestures tab
        app.tabBars.buttons["Жесты"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Жесты"].waitForExistence(timeout: 6))
        capture("04-buds-gestures")

        // Back to Home and inspect sheets
        app.tabBars.buttons["Наушники"].firstMatch.tap()
        XCTAssertTrue(scanner.waitForExistence(timeout: 6))
        scanner.tap()
        XCTAssertTrue(app.buttons["Готово"].firstMatch.waitForExistence(timeout: 6))
        capture("05-buds-scanner")
        app.buttons["Готово"].firstMatch.tap()

        let settings = app.buttons["buds.settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 6))
        settings.tap()
        XCTAssertTrue(app.buttons["Готово"].firstMatch.waitForExistence(timeout: 6))
        capture("06-buds-settings")
        app.buttons["Готово"].firstMatch.tap()

        if list.exists { list.swipeUp() }
        let guide = app.buttons["buds.guide"].firstMatch
        if guide.waitForExistence(timeout: 5) {
            guide.tap()
            XCTAssertTrue(app.buttons["Понятно"].firstMatch.waitForExistence(timeout: 6))
            capture("07-buds-guide")
            app.buttons["Понятно"].firstMatch.tap()
        }
    }

    func testFindBudsRadarAndDisconnectedState() {
        launch("finding")
        let find = app.buttons["buds.find"].firstMatch
        if !find.waitForExistence(timeout: 6) {
            let list = app.tables.firstMatch.exists ? app.tables.firstMatch : app.collectionViews.firstMatch
            if list.exists { list.swipeUp() }
        }
        if find.waitForExistence(timeout: 6) {
            find.tap()
            XCTAssertTrue(app.buttons["Готово"].firstMatch.waitForExistence(timeout: 6))
            capture("08-buds-find")
        }

        launch("disconnected")
        XCTAssertTrue(app.buttons["buds.demo"].firstMatch.waitForExistence(timeout: 12))
        capture("09-buds-disconnected")
    }
}
