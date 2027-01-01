import XCTest

// Run this against the Apple TV simulator. The app receives real remote input.
final class FlightTests: XCTestCase {
    func testScene() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let remote = XCUIRemote.shared
        app.launchEnvironment["UITEST_PRESET"] = "Current"
        app.launchEnvironment["UITEST_TIMER"] = "fast"
        app.launch()
        let screen = app.buttons["flight"]
        XCTAssertTrue(screen.waitForExistence(timeout: 12))
        remote.press(.select)
        let preset = app.buttons["Flight preset"]
        XCTAssertTrue(preset.waitForExistence(timeout: 6))
        XCTAssertEqual(preset.value as? String, "Current")
        remote.press(.right)
        XCTAssertEqual(preset.value as? String, "Ebb")
        remote.press(.left)
        remote.press(.down)
        let mode = app.buttons["Course"]
        XCTAssertTrue(mode.hasFocus)
        remote.press(.right)
        XCTAssertEqual(mode.value as? String, "Port")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Controls"
        shot.lifetime = .keepAlways
        add(shot)
        for (label, expected) in [("Color", "Nebula"), ("Speed", "1.25×"), ("Flow density", "105%"),
                                 ("Light shafts", "110%"), ("Brightness", "95%"),
                                 ("Frame rate", "Cinematic 24 fps"), ("Sleep timer", "15 min")] {
            remote.press(.down)
            let row = app.buttons[label]
            XCTAssertTrue(row.hasFocus)
            if label == "Frame rate" {
                XCTAssertEqual(app.buttons[label].value as? String, "Smooth 60 fps")
            }
            remote.press(label == "Brightness" ? .left : .right)
            if label == "Frame rate" {
                XCTAssertEqual(app.buttons[label].value as? String, "Cinematic 24 fps")
                let cinematic = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                cinematic.name = "Cinematic"
                cinematic.lifetime = .keepAlways
                add(cinematic)
                remote.press(.left)
                XCTAssertEqual(app.buttons[label].value as? String, "Smooth 60 fps")
                remote.press(.right)
            }
            XCTAssertEqual(row.value as? String, expected)
        }
        XCTAssertTrue(screen.waitForExistence(timeout: 9))
        XCTAssertEqual(screen.label, "Resume flight")
        remote.press(.select)
        remote.press(.playPause)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Paused'")).firstMatch.waitForExistence(timeout: 4))
        remote.press(.playPause)
        app.terminate()
        app.launchEnvironment = [:]
        app.launch()
        XCTAssertTrue(screen.waitForExistence(timeout: 10))
        remote.press(.select)
        XCTAssertTrue(preset.waitForExistence(timeout: 5))
        XCTAssertEqual(mode.value as? String, "Port")
        XCTAssertEqual(app.buttons["Speed"].value as? String, "1.25×")
        XCTAssertEqual(app.buttons["Sleep timer"].value as? String, "Off")
        XCTAssertEqual(app.buttons["Frame rate"].value as? String, "Cinematic 24 fps")
        remote.press(.right)
        XCTAssertEqual(app.buttons["Frame rate"].value as? String, "Cinematic 24 fps")
        remote.press(.menu)
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
    }
}
