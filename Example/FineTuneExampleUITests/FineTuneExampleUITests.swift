//
//  FineTuneExampleUITests.swift
//  FineTuneExampleUITests
//
//  Real touches against the real app: that opening the panel lifts the
//  app rather than covering it, that the lifted app still takes taps,
//  that the button in the panel's header gives the app the whole screen
//  and lifts it again, and that each kind of row changes what it is
//  bound to.
//

import XCTest

final class FineTuneExampleUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        launch()
    }

    /// Launches on a page: the one with every preset by default, which
    /// most of these tests drive. `nil` is the home screen. Nothing is
    /// said about the app's size or the panel's height: each launch
    /// starts lifted at the regular height on its own.
    private func launch(_ extra: [String] = [], screen: String? = "together") {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments += ["-FineTune.haptics", "NO", "-FineTune.look", "dark", "-FineTune.slider", "fill",
                                "-FineTune.openGesture", "threeFingerTap"] + extra
        if let screen { app.launchArguments += ["-example.screen", screen] }
        app.launch()
    }

    private var screenWidth: CGFloat { app.windows.firstMatch.frame.width }
    /// The button at the end of the panel's header. It is there exactly
    /// while the panel is, so it also answers "is the panel open".
    private var expandButton: XCUIElement { app.buttons["FineTune.expand"] }
    private var navigationBar: XCUIElement { app.navigationBars.firstMatch }

    private func row(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "FineTune.row.\(label)").firstMatch
    }

    private func openPanel() {
        app.buttons["page.tune"].tap()
        XCTAssertTrue(expandButton.waitForExistence(timeout: 3), "the panel did not open")
        // Let the lift settle.
        Thread.sleep(forTimeInterval: 0.9)
    }

    func testOpeningLiftsTheAppInsteadOfCoveringIt() {
        let fullWidth = navigationBar.frame.width
        openPanel()

        let lifted = navigationBar.frame
        XCTAssertLessThan(lifted.width, fullWidth * 0.7, "the app should shrink into a preview")
        XCTAssertGreaterThan(lifted.width, fullWidth * 0.3)
        XCTAssertLessThan(lifted.maxY, expandButton.frame.minY, "the app should sit above the panel")
        XCTAssertTrue(stage.exists, "and still be the app")
    }

    /// Using the panel must not disturb the lift. A touch on the panel
    /// once made its window the key window, and UIKit answered by
    /// re-fitting the app's window to the screen: the app filled the
    /// display again, laid out at twice the size and drawn small.
    func testTheAppStaysLiftedWhileThePanelIsUsed() {
        openPanel()
        let lifted = navigationBar.frame
        func assertStillLifted(after step: String) {
            Thread.sleep(forTimeInterval: 0.5)
            let now = navigationBar.frame
            XCTAssertEqual(now.width, lifted.width, accuracy: 0.5, "the app changed size after \(step)")
            XCTAssertEqual(now.minX, lifted.minX, accuracy: 0.5, "the app moved after \(step)")
            XCTAssertEqual(now.minY, lifted.minY, accuracy: 0.5, "the app moved after \(step)")
        }

        row("Outline").tap()
        assertStillLifted(after: "a toggle")
        app.buttons["FineTune.tab.Letters"].tap()
        assertStillLifted(after: "a change of tab")
        row("Typeface").tap()
        assertStillLifted(after: "a choice")
        app.buttons["FineTune.tab.Shape"].tap()
        let slider = row("Corner radius")
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)))
        assertStillLifted(after: "a slider")

        // And the lifted app still answers where it is drawn: its own
        // button, pressed in the preview, closes the panel.
        app.buttons["page.open"].tap()
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3), "a tap on the lifted app should still land")
    }

    /// On the stepper's page, which has a control of its own in the
    /// app: pressed in the preview it changes the tiles, and neither
    /// closes the panel nor disturbs the lift.
    func testTheLiftedAppStillTakesTouches() {
        launch(screen: "stepper")
        XCTAssertTrue(stage.waitForExistence(timeout: 3))
        openPanel()
        let lifted = navigationBar.frame
        XCTAssertTrue(stageValue.hasPrefix("1 tiles"), stageValue)

        app.otherElements["specimen.live"].buttons["Increase Tiles"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertTrue(stageValue.hasPrefix("2 tiles"), "a tap on the lifted app should land: \(stageValue)")
        XCTAssertTrue(expandButton.exists, "and should leave the panel open")
        XCTAssertEqual(navigationBar.frame.width, lifted.width, accuracy: 0.5, "with the app lifted as it was")
        XCTAssertEqual(navigationBar.frame.minY, lifted.minY, accuracy: 0.5)
    }

    func testAToggleRowChangesTheApp() {
        openPanel()
        XCTAssertTrue(stageValue.contains("plain"), stageValue)
        row("Outline").tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.contains("outlined"), stageValue)
    }

    func testAChoiceRowCyclesOnTap() {
        openPanel()
        app.buttons["FineTune.tab.Letters"].tap()
        let face = row("Typeface")
        XCTAssertTrue(face.waitForExistence(timeout: 2))
        XCTAssertEqual(face.value as? String, "Standard")
        face.tap()
        XCTAssertEqual(face.value as? String, "Rounded")
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.contains("rounded"), "the app should follow: \(stageValue)")
        face.tap()
        XCTAssertEqual(face.value as? String, "Serif")
        face.tap()
        XCTAssertEqual(face.value as? String, "Mono")
        face.tap()
        XCTAssertEqual(face.value as? String, "Standard", "the last option wraps to the first")
    }

    func testAChoiceRowScrubsBothWays() {
        openPanel()
        app.buttons["FineTune.tab.Letters"].tap()
        let face = row("Typeface")
        XCTAssertTrue(face.waitForExistence(timeout: 2))
        let middle = face.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.05, thenDragTo: face.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)))
        XCTAssertEqual(face.value as? String, "Mono", "a drag right steps forward and stops at the end")
        middle.press(forDuration: 0.05, thenDragTo: face.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)))
        XCTAssertEqual(face.value as? String, "Standard", "a drag left steps back")
    }

    func testASegmentedChoicePicksDirectly() {
        openPanel()
        app.buttons["FineTune.tab.Letters"].tap()
        let weight = row("Weight")
        XCTAssertTrue(weight.waitForExistence(timeout: 2))
        XCTAssertEqual(weight.value as? String, "Regular")
        weight.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(weight.value as? String, "Bold")
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.contains("bold"), "the app should follow: \(stageValue)")
        weight.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        XCTAssertEqual(weight.value as? String, "Light", "a tap on the label moves to the next option, round to the first")
    }

    func testASliderRowScrubsAndResets() {
        openPanel()
        let radius = row("Corner radius")
        XCTAssertTrue(radius.waitForExistence(timeout: 2))
        XCTAssertEqual(radius.value as? String, "24\u{2009}pt")

        let start = radius.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        let end = radius.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end)
        XCTAssertEqual(radius.value as? String, "48\u{2009}pt", "a long drag right should reach the top of the range")
        XCTAssertTrue(stageValue.contains("radius 48"), stageValue)

        radius.doubleTap()
        XCTAssertEqual(radius.value as? String, "24\u{2009}pt", "a double tap returns to the designed value")
    }

    func testAnActionRowRuns() {
        openPanel()
        let outline = row("Outline")
        XCTAssertEqual(outline.value as? String, "Off")
        outline.tap()
        XCTAssertEqual(outline.value as? String, "On")

        app.buttons["FineTune.tab.Motion"].tap()
        row("Replay").tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.contains("replayed 1"), stageValue)
        row("Reset the tiles").tap()
        app.buttons["FineTune.tab.Shape"].tap()
        XCTAssertEqual(row("Outline").value as? String, "Off")
    }

    /// The app's own button closes what it opened, pressed where it now
    /// is: in the lifted app.
    func testClosingPutsTheAppBack() {
        let fullWidth = navigationBar.frame.width
        openPanel()
        app.buttons["page.tune"].tap()
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertEqual(navigationBar.frame.width, fullWidth, accuracy: 0.5)

        // And it opens again.
        openPanel()
        XCTAssertLessThan(navigationBar.frame.width, fullWidth * 0.7)
    }

    /// A tap on the backdrop closes the panel: on either side of the
    /// lifted app, and in the gap between it and the panel.
    func testATapOnTheBackdropClosesThePanel() {
        let fullWidth = navigationBar.frame.width
        let origin = app.coordinate(withNormalizedOffset: .zero)
        for place in ["left", "right", "gap"] {
            openPanel()
            let bar = navigationBar.frame
            XCTAssertGreaterThan(bar.minX, 40, "there should be backdrop beside the lifted app")
            let point: CGVector
            switch place {
            case "left": point = CGVector(dx: bar.minX / 2, dy: bar.maxY + 80)
            case "right": point = CGVector(dx: screenWidth - bar.minX / 2, dy: bar.maxY + 80)
            // Just above the panel's top edge, which is 7 pt over its grabber.
            default: point = CGVector(dx: screenWidth / 2, dy: expandButton.frame.minY - 24)
            }
            origin.withOffset(point).tap()
            XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3), "a tap on the backdrop (\(place)) should close the panel")
            Thread.sleep(forTimeInterval: 0.4)
            XCTAssertEqual(navigationBar.frame.width, fullWidth, accuracy: 0.5)
        }
    }

    // MARK: The whole screen

    /// The button in the header gives the app the whole screen, with the
    /// panel over its foot, and lifts it again. The panel does not move
    /// for either, and the app takes touches at both sizes.
    func testTheExpandButtonGivesTheAppTheWholeScreenAndLiftsItAgain() {
        let full = navigationBar.frame
        openPanel()
        let lifted = navigationBar.frame
        let button = expandButton.frame
        XCTAssertEqual(expandButton.value as? String, "Lifted")
        XCTAssertGreaterThanOrEqual(button.width, 44, "the button should be a full target")
        XCTAssertGreaterThanOrEqual(button.height, 44)

        expandButton.tap()
        Thread.sleep(forTimeInterval: 1.1)
        XCTAssertEqual(expandButton.value as? String, "Full screen")
        let grown = navigationBar.frame
        XCTAssertEqual(grown.width, full.width, accuracy: 0.5, "the app should be full size again")
        XCTAssertEqual(grown.minY, full.minY, accuracy: 0.5, "and back where it was")
        XCTAssertTrue(expandButton.exists, "with the panel still open over it")
        XCTAssertEqual(expandButton.frame.minY, button.minY, accuracy: 0.5, "the panel should not have moved")

        // The full-size app is still the app: its top is in reach above the panel.
        XCTAssertTrue(app.buttons["page.tune"].isHittable, "the top of the page should be in reach")
        // And the panel still works over it.
        XCTAssertTrue(stageValue.contains("plain"), stageValue)
        row("Outline").tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.contains("outlined"), stageValue)

        expandButton.tap()
        Thread.sleep(forTimeInterval: 1.1)
        XCTAssertEqual(expandButton.value as? String, "Lifted")
        let again = navigationBar.frame
        XCTAssertEqual(again.width, lifted.width, accuracy: 0.5, "the app should lift into the same preview")
        XCTAssertEqual(again.minY, lifted.minY, accuracy: 0.5)
        XCTAssertEqual(expandButton.frame.minY, button.minY, accuracy: 0.5)
    }

    /// A change of size is kept while the app runs: the panel closed
    /// and opened again, and the page left and come back to, it is how
    /// it was left. A launch starts from the design again: the app
    /// lifted, the panel at its regular height.
    func testAChangeOfSizeLastsUntilTheAppIsLaunchedAgain() {
        let fullWidth = navigationBar.frame.width
        openPanel()
        let liftedWidth = navigationBar.frame.width
        let regularTop = expandButton.frame.minY
        XCTAssertEqual(expandButton.value as? String, "Lifted")

        // Made taller, and the app left full size.
        let grip = app.buttons["FineTune.tab.Shape"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        grip.press(forDuration: 0.05, thenDragTo: grip.withOffset(CGVector(dx: 0, dy: -140)))
        Thread.sleep(forTimeInterval: 0.9)
        let tallTop = expandButton.frame.minY
        XCTAssertLessThan(tallTop, regularTop - 40, "the panel should be taller")
        expandButton.tap()
        Thread.sleep(forTimeInterval: 1.1)
        XCTAssertEqual(expandButton.value as? String, "Full screen")

        // Closed from the app's own button, and opened again.
        app.buttons["page.tune"].tap()
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.6)
        openPanel()
        XCTAssertEqual(expandButton.value as? String, "Full screen", "opening again should keep the app full size")
        XCTAssertEqual(navigationBar.frame.width, fullWidth, accuracy: 0.5)
        XCTAssertEqual(expandButton.frame.minY, tallTop, accuracy: 0.5, "and the panel at the height it was left")

        // Back a page, and in again.
        app.buttons["page.tune"].tap()
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.6)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["home.All together"].waitForExistence(timeout: 3))
        app.buttons["home.All together"].tap()
        XCTAssertTrue(app.buttons["page.tune"].waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.6)
        openPanel()
        XCTAssertEqual(expandButton.value as? String, "Full screen", "leaving the page should not undo the choice")
        XCTAssertEqual(navigationBar.frame.width, fullWidth, accuracy: 0.5)
        XCTAssertEqual(expandButton.frame.minY, tallTop, accuracy: 0.5)

        // Launched again: back to the design.
        launch()
        openPanel()
        XCTAssertEqual(expandButton.value as? String, "Lifted", "a launch should start lifted")
        XCTAssertEqual(navigationBar.frame.width, liftedWidth, accuracy: 0.5)
        XCTAssertEqual(expandButton.frame.minY, regularTop, accuracy: 0.5, "with the panel at its regular height")
    }

    // MARK: Opening without a button

    func testAThreeFingerTapOpensThePanel() throws {
        XCTAssertFalse(expandButton.exists)
        let middle = app.windows.firstMatch.frame
        try threeFingerTap(at: CGPoint(x: middle.midX, y: middle.midY))
        XCTAssertTrue(expandButton.waitForExistence(timeout: 3), "three fingers on the app should open the panel")
    }

    /// Three fingers belong to the panel. Each lands on a different
    /// entry here, where each alone would be a tap: none is opened.
    func testAThreeFingerTapOnTheAppOpensThePanelWithoutPressingWhatIsUnderIt() throws {
        launch(screen: nil)
        let version = app.staticTexts["home.version"]
        XCTAssertTrue(version.waitForExistence(timeout: 3))
        let above = app.buttons["home.Stepper"].frame
        let entry = app.buttons["home.Toggle"].frame
        try threeFingerTap(at: CGPoint(x: entry.midX, y: entry.midY), spread: entry.midY - above.midY, stacked: true)
        XCTAssertTrue(expandButton.waitForExistence(timeout: 3), "three fingers on the app should open the panel")
        Thread.sleep(forTimeInterval: 0.9)
        XCTAssertFalse(app.staticTexts["page.title"].exists, "an entry under the fingers should not have been opened")
        XCTAssertTrue(version.exists, "the app should still be on its home screen")
    }

    func testAThreeFingerTapOnThePanelClosesItWithoutPressingARow() throws {
        openPanel()
        let outline = row("Outline")
        XCTAssertEqual(outline.value as? String, "Off")
        try threeFingerTap(at: CGPoint(x: outline.frame.midX, y: outline.frame.midY))
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3), "three fingers on the panel should close it")
        Thread.sleep(forTimeInterval: 0.4)
        XCTAssertTrue(stageValue.contains("plain"), "the row under the fingers should not have been pressed: \(stageValue)")
    }

    func testAThreeFingerTapOnTheLiftedAppClosesThePanel() throws {
        openPanel()
        let bar = navigationBar.frame
        try threeFingerTap(at: CGPoint(x: bar.midX, y: bar.maxY + 60), spread: 30)
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3), "three fingers on the preview should close it")
    }

    func testATripleTapOpensThePanelWhenChosen() {
        app.terminate()
        launch(["-FineTune.openGesture", "tripleTap"])
        navigationBar.tap(withNumberOfTaps: 3, numberOfTouches: 1)
        XCTAssertTrue(expandButton.waitForExistence(timeout: 3), "three quick taps should open the panel")
    }

    // MARK: Dragging the panel

    func testDraggingTheHeaderUpMakesThePanelTaller() {
        openPanel()
        let before = expandButton.frame.minY
        let grip = app.buttons["FineTune.tab.Shape"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        grip.press(forDuration: 0.05, thenDragTo: grip.withOffset(CGVector(dx: 0, dy: -140)))
        Thread.sleep(forTimeInterval: 0.9)
        XCTAssertLessThan(expandButton.frame.minY, before - 40, "the panel should settle at a taller height")
        XCTAssertLessThan(navigationBar.frame.maxY, expandButton.frame.minY, "and the app should still clear it")
    }

    func testDraggingTheHeaderDownClosesThePanel() {
        let fullWidth = navigationBar.frame.width
        openPanel()
        let grip = app.buttons["FineTune.tab.Shape"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        grip.press(forDuration: 0.05, thenDragTo: grip.withOffset(CGVector(dx: 0, dy: 320)))
        XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3), "a long drag down should close the panel")
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertEqual(navigationBar.frame.width, fullWidth, accuracy: 0.5)
    }

    // MARK: FineTune's own options

    /// The options page changes FineTune itself, which the screen that
    /// declared the panel never hears about: its rows must still show
    /// what they are set to, and a change of colours must not move
    /// anything.
    func testChangingTheLookUpdatesItsRowAndMovesNothing() {
        openPanel()
        app.buttons["FineTune.tab.Panel"].tap()
        Thread.sleep(forTimeInterval: 0.6)

        let colours = row("Colours")
        let watched = ["Colours", "Rows", "Corners", "Tabs"]
        func places() -> [CGRect] {
            watched.map { row($0).frame } + [expandButton.frame, navigationBar.frame, app.buttons["FineTune.tab.Panel"].frame]
        }
        let before = places()
        XCTAssertEqual(colours.value as? String, "Dark")

        for look in ["Light", "Dark"] {
            colours.tap()
            Thread.sleep(forTimeInterval: 0.6)
            XCTAssertEqual(colours.value as? String, look, "the row should say what the panel now looks like")
            for (was, now) in zip(before, places()) {
                XCTAssertEqual(now.minX, was.minX, accuracy: 0.5, "something moved sideways in \(look)")
                XCTAssertEqual(now.minY, was.minY, accuracy: 0.5, "something moved up or down in \(look)")
                XCTAssertEqual(now.width, was.width, accuracy: 0.5, "something changed width in \(look)")
                XCTAssertEqual(now.height, was.height, accuracy: 0.5, "something changed height in \(look)")
            }
        }
    }

    // MARK: The showcase

    private var stage: XCUIElement { app.descendants(matching: .any).matching(identifier: "demo.stage").firstMatch }
    private var stageValue: String { stage.value as? String ?? "" }

    /// A row of the specimen at the top of a component's page.
    private func liveRow(_ label: String) -> XCUIElement {
        app.otherElements["specimen.live"].descendants(matching: .any)
            .matching(identifier: "FineTune.row.\(label)").firstMatch
    }

    /// A row in the panel itself, on a page that draws rows of the same
    /// name in its own content.
    private func panelRow(_ label: String) -> XCUIElement? {
        let top = expandButton.frame.minY
        return app.descendants(matching: .any).matching(identifier: "FineTune.row.\(label)")
            .allElementsBoundByIndex.first { $0.frame.minY > top }
    }

    /// The way into the panel from a toolbar is a full target: 44 pt
    /// across, like the system's own back button beside it. The button
    /// reports only the 36 pt its symbol is laid out in, so the target
    /// is proved by touching it: 20 pt out from the middle, each way.
    func testTheToolbarButtonIsAFullTarget() {
        launch(screen: "slider")
        let tune = app.buttons["page.tune"]
        XCTAssertTrue(tune.waitForExistence(timeout: 3))
        XCTAssertEqual(tune.label, "Tune")
        let back = navigationBar.buttons["BackButton"].frame
        XCTAssertEqual(back.width, 44, accuracy: 0.5)
        XCTAssertEqual(tune.frame.midY, back.midY, accuracy: 0.5, "the two should sit on one line")
        XCTAssertEqual(screenWidth - tune.frame.midX, back.midX, accuracy: 0.5, "and the same distance in from their edges")

        let middle = CGPoint(x: tune.frame.midX, y: tune.frame.midY)
        for (dx, dy) in [(-20.0, 0.0), (20, 0), (0, -20), (0, 20)] {
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: middle.x + dx, dy: middle.y + dy)).tap()
            XCTAssertTrue(expandButton.waitForExistence(timeout: 2), "a tap \(dx), \(dy) from the middle should open the panel")
            Thread.sleep(forTimeInterval: 0.8)
            app.buttons["page.tune"].tap()
            XCTAssertTrue(expandButton.waitForNonExistence(timeout: 3))
            Thread.sleep(forTimeInterval: 0.6)
        }
    }

    func testTheHomeScreenNamesTheKitAndLeadsToEveryPage() {
        launch(screen: nil)
        XCTAssertTrue(app.staticTexts["home.version"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["home.version"].label, "Version 0.1.2")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'FineTune'")).firstMatch.exists)

        for name in ["Slider", "Stepper", "Toggle", "Choice", "Colour", "Action", "Readout", "Note",
                     "All together"] {
            XCTAssertTrue(app.buttons["home.\(name)"].exists, "no way in to \(name)")
        }

        app.buttons["home.Slider"].tap()
        let title = app.staticTexts["page.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 3))
        XCTAssertEqual(title.label, "Slider")

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["home.version"].waitForExistence(timeout: 3))
    }

    func testTheRowsOnAComponentPageAreLive() {
        launch(screen: "stepper")
        XCTAssertTrue(stage.waitForExistence(timeout: 3))
        XCTAssertTrue(stageValue.hasPrefix("1 tiles"), stageValue)

        app.otherElements["specimen.live"].buttons["Increase Tiles"].tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.hasPrefix("2 tiles"), stageValue)
    }

    func testAComponentPageOpensItsOwnPanel() throws {
        launch(screen: "toggle")
        XCTAssertTrue(stage.waitForExistence(timeout: 3))
        let fullWidth = stage.frame.width

        app.buttons["page.tune"].tap()
        XCTAssertTrue(expandButton.waitForExistence(timeout: 3), "the panel did not open")
        Thread.sleep(forTimeInterval: 0.9)
        XCTAssertLessThan(stage.frame.width, fullWidth * 0.7, "the page should be lifted above its panel")
        XCTAssertTrue(app.buttons["FineTune.tab.Panel"].exists, "the page's panel should carry FineTune's own options")

        let outline = try XCTUnwrap(panelRow("Outline"), "the panel should hold the page's controls")
        XCTAssertTrue(stageValue.contains("plain"), stageValue)
        outline.tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(stageValue.contains("outlined"), stageValue)
    }

    /// A finger resting on a slider lights the row up without moving
    /// it, and the drag that follows still works: in every style, the
    /// glass ones included, whose lens and whose glass fill must not
    /// take the touch.
    func testASliderAnswersARestingFingerAndThenDrags() {
        for style in ["fill", "glass", "glassFill"] {
            launch(["-FineTune.slider", style], screen: "slider")
            let radius = liveRow("Corner radius")
            XCTAssertTrue(radius.waitForExistence(timeout: 3))
            let before = radius.value as? String
            XCTAssertTrue(stageValue.contains("radius 24"), stageValue)

            radius.press(forDuration: 0.8)
            XCTAssertEqual(radius.value as? String, before, "resting on a \(style) slider should not move it")

            let from = radius.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.3, thenDragTo: radius.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
            Thread.sleep(forTimeInterval: 0.4)
            XCTAssertNotEqual(radius.value as? String, before, "a \(style) slider should follow a drag")
            XCTAssertFalse(stageValue.contains("radius 24"), stageValue)
        }
    }

    // MARK: Three fingers

    /// Three fingers down and up together, side by side around `point`,
    /// or one above the other when `stacked`.
    ///
    /// `XCUIElement.tap(withNumberOfTaps:numberOfTouches:)` cannot place
    /// three fingers on this Xcode ("unable to compute coordinates"), so
    /// the touches are put together from the same event records XCTest
    /// builds its own gestures from. Skips, rather than fails, if a
    /// later Xcode takes those away.
    private func threeFingerTap(at point: CGPoint, spread: CGFloat = 44, stacked: Bool = false) throws {
        guard let pathClass = NSClassFromString("XCPointerEventPath"),
              let recordClass = NSClassFromString("XCSynthesizedEventRecord")
        else { throw XCTSkip("this Xcode has no event records to build a three-finger tap from") }

        let touchDown = NSSelectorFromString("initForTouchAtPoint:offset:")
        let liftUp = NSSelectorFromString("liftUpAtOffset:")
        let makeRecord = NSSelectorFromString("initWithName:interfaceOrientation:")
        let addPath = NSSelectorFromString("addPointerEventPath:")
        let synthesize = NSSelectorFromString("synthesizeWithError:")
        guard let touchDownMethod = class_getInstanceMethod(pathClass, touchDown),
              let liftUpMethod = class_getInstanceMethod(pathClass, liftUp),
              let makeRecordMethod = class_getInstanceMethod(recordClass, makeRecord),
              class_getInstanceMethod(recordClass, addPath) != nil,
              let synthesizeMethod = class_getInstanceMethod(recordClass, synthesize)
        else { throw XCTSkip("this Xcode builds its event records differently") }

        typealias TouchDown = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Unmanaged<AnyObject>
        typealias LiftUp = @convention(c) (AnyObject, Selector, Double) -> Void
        typealias MakeRecord = @convention(c) (AnyObject, Selector, NSString, Int) -> Unmanaged<AnyObject>
        typealias Synthesize = @convention(c) (AnyObject, Selector, UnsafeMutablePointer<NSError?>?) -> Bool

        func allocate(_ type: AnyClass) -> AnyObject {
            (type as AnyObject).perform(NSSelectorFromString("alloc")).takeUnretainedValue()
        }

        let record = unsafeBitCast(method_getImplementation(makeRecordMethod), to: MakeRecord.self)(
            allocate(recordClass), makeRecord, "three finger tap", UIInterfaceOrientation.portrait.rawValue
        ).takeUnretainedValue()

        for finger in -1...1 {
            let offset = CGFloat(finger) * spread
            let spot = stacked ? CGPoint(x: point.x, y: point.y + offset) : CGPoint(x: point.x + offset, y: point.y)
            let path = unsafeBitCast(method_getImplementation(touchDownMethod), to: TouchDown.self)(
                allocate(pathClass), touchDown, spot, 0
            ).takeUnretainedValue()
            unsafeBitCast(method_getImplementation(liftUpMethod), to: LiftUp.self)(path, liftUp, 0.09)
            _ = record.perform(addPath, with: path)
        }

        var error: NSError?
        let sent = unsafeBitCast(method_getImplementation(synthesizeMethod), to: Synthesize.self)(record, synthesize, &error)
        XCTAssertTrue(sent, "the three-finger tap could not be sent: \(error?.localizedDescription ?? "no reason given")")
    }
}
