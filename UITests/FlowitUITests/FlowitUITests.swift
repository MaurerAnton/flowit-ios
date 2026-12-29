// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import XCTest

final class FlowitUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testMainMenuTutorialAndPackSelection() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"]
        app.launch()

        XCTAssertTrue(app.staticTexts["main_title"].waitForExistence(timeout: 8))
        let startButton = app.buttons["menu_start_button"]
        XCTAssertTrue(startButton.exists)
        startButton.tap()

        // Tutorial page 1
        XCTAssertTrue(app.staticTexts["tutorial_page1_title"].waitForExistence(timeout: 5))
        app.buttons["tutorial_next_button"].tap()

        // Tutorial page 2
        XCTAssertTrue(app.staticTexts["tutorial_page2_title"].waitForExistence(timeout: 5))

        // Advance to Level Pack Select
        app.buttons["tutorial_primary_button"].tap()
        XCTAssertTrue(app.buttons["pack_button_easy"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pack_button_medium"].exists)
        XCTAssertTrue(app.buttons["pack_button_hard"].exists)
        XCTAssertTrue(app.buttons["pack_button_community"].exists)
    }

    func testPlayLevelOneSolveWinAndAdvance() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-fast", "--ui-test-unlock-all"]
        app.launch()

        // Starts on LevelPackSelect in fast mode
        let easyPack = app.buttons["pack_button_easy"]
        XCTAssertTrue(easyPack.waitForExistence(timeout: 8))
        easyPack.tap()

        // Open Level 1 (index 0)
        let levelZero = app.buttons["level_cell_0"]
        XCTAssertTrue(levelZero.waitForExistence(timeout: 5))
        levelZero.tap()

        // Wait for game board
        let tileA5 = app.descendants(matching: .any)["tile_0_4"]
        XCTAssertTrue(tileA5.waitForExistence(timeout: 5))

        // Execute Level 0 optimal solution: A5(0,4), E1(4,0), E5(4,4), C3(2,2)
        tileA5.tap()
        app.descendants(matching: .any)["tile_4_0"].tap()
        app.descendants(matching: .any)["tile_4_4"].tap()
        app.descendants(matching: .any)["tile_2_2"].tap()

        // Win dialog must appear
        let winDialog = app.descendants(matching: .any)["game_win_dialog"]
        XCTAssertTrue(winDialog.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["game_win_message"].exists)

        // Advance to Level 2
        app.buttons["game_win_next_button"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["game_screen"].waitForExistence(timeout: 5))
    }

    func testUndoRestartAndHintControls() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-fast", "--ui-test-unlock-all"]
        app.launch()

        let easyPack = app.buttons["pack_button_easy"]
        XCTAssertTrue(easyPack.waitForExistence(timeout: 8))
        easyPack.tap()

        let levelZero = app.buttons["level_cell_0"]
        XCTAssertTrue(levelZero.waitForExistence(timeout: 5))
        levelZero.tap()

        let tileA5 = app.descendants(matching: .any)["tile_0_4"]
        XCTAssertTrue(tileA5.waitForExistence(timeout: 5))

        // Make a move
        tileA5.tap()
        let stepsLabel = app.staticTexts["game_steps_value"]
        XCTAssertTrue(stepsLabel.waitForExistence(timeout: 3))
        XCTAssertEqual(stepsLabel.label, "1")

        // Undo
        let undoButton = app.buttons["game_undo_button"]
        XCTAssertTrue(undoButton.exists)
        undoButton.tap()
        XCTAssertEqual(stepsLabel.label, "0")

        // Make two moves then restart
        tileA5.tap()
        app.descendants(matching: .any)["tile_4_0"].tap()
        XCTAssertEqual(stepsLabel.label, "2")
        app.buttons["game_restart_button"].tap()
        XCTAssertEqual(stepsLabel.label, "0")

        // Request hint highlights cell without changing steps
        app.buttons["game_hint_button"].tap()
        XCTAssertEqual(stepsLabel.label, "0")
    }

    func testSettingsAndAboutScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"]
        app.launch()

        let settingsButton = app.buttons["menu_settings_button"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 8))
        settingsButton.tap()

        let soundToggle = app.buttons["settings_sound_toggle"]
        XCTAssertTrue(soundToggle.waitForExistence(timeout: 5))
        XCTAssertEqual(soundToggle.value as? String, "ON")
        soundToggle.tap()
        XCTAssertEqual(soundToggle.value as? String, "OFF")

        let hapticsToggle = app.buttons["settings_haptics_toggle"]
        XCTAssertTrue(hapticsToggle.exists)
        XCTAssertEqual(hapticsToggle.value as? String, "ON")
        hapticsToggle.tap()
        XCTAssertEqual(hapticsToggle.value as? String, "OFF")

        let schemeButton = app.buttons["settings_colorscheme_button"]
        XCTAssertTrue(schemeButton.exists)
        schemeButton.tap()

        // Open About & License screen
        let aboutButton = app.buttons["settings_about_button"]
        var attempts = 0
        while !aboutButton.isHittable && attempts < 4 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(aboutButton.waitForExistence(timeout: 5))
        aboutButton.tap()

        XCTAssertTrue(app.staticTexts["Flowit-Game/Flowit"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["GPL-3.0-only"].exists)

        app.buttons["about_back_button"].tap()
        XCTAssertTrue(app.buttons["settings_back_button"].waitForExistence(timeout: 5))
    }
}
