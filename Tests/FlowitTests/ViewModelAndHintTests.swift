// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import XCTest
@testable import FlowitCore

final class ViewModelAndHintTests: XCTestCase {

    func testGameViewModelPlaythroughUndoRestartWinAndSounds() {
        let catalog = LevelCatalog.builtIn
        let store = ProgressStore(storageURL: nil)
        let recorder = RecordingSoundPlayer()
        let level0 = catalog.easy.level(at: 0)

        let vm = GameViewModel(
            level: level0,
            store: store,
            catalog: catalog,
            soundPlayer: recorder,
            animated: false
        )

        XCTAssertFalse(vm.isLocked)
        XCTAssertEqual(vm.stepsUsed, 0)
        XCTAssertFalse(vm.canUndo)
        XCTAssertFalse(vm.isWon)

        // Non-interactive tap does nothing
        vm.tapCell(col: 0, row: 0)
        XCTAssertEqual(vm.stepsUsed, 0)
        XCTAssertTrue(recorder.playedEvents.isEmpty)

        // Tap A5 = (0,4)
        vm.tapCell(col: 0, row: 4)
        XCTAssertEqual(vm.stepsUsed, 1)
        XCTAssertTrue(vm.canUndo)
        XCTAssertEqual(vm.fieldAt(col: 0, row: 1).modifier, .blue)
        XCTAssertTrue(recorder.playedEvents.contains(.click))
        XCTAssertTrue(recorder.playedEvents.contains(.fill))

        // Undo restores initial state
        vm.undo()
        XCTAssertEqual(vm.stepsUsed, 0)
        XCTAssertFalse(vm.canUndo)
        XCTAssertEqual(vm.fieldAt(col: 0, row: 1).modifier, .empty)

        // Play all 4 optimal moves: A5, E1, E5, C3
        vm.tapCell(col: 0, row: 4)
        vm.tapCell(col: 4, row: 0)
        vm.tapCell(col: 4, row: 4)
        vm.tapCell(col: 2, row: 2)

        XCTAssertEqual(vm.stepsUsed, 4)
        XCTAssertTrue(vm.isWon)
        XCTAssertTrue(vm.isOptimalSolved)
        XCTAssertTrue(recorder.playedEvents.contains(.won))
        XCTAssertTrue(store.isSolved(levelNumber: 0))
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 4)
        XCTAssertTrue(store.isPerfect(level0))

        // Taps blocked after win
        vm.tapCell(col: 0, row: 4)
        XCTAssertEqual(vm.stepsUsed, 4)

        // Restart clears board and steps
        vm.restart()
        XCTAssertEqual(vm.stepsUsed, 0)
        XCTAssertFalse(vm.isWon)
        XCTAssertEqual(vm.fieldAt(col: 0, row: 1).modifier, .empty)
    }

    func testGameViewModelNewBestFlagWhenBeatingPriorSolvedScore() {
        let catalog = LevelCatalog.builtIn
        let store = ProgressStore(storageURL: nil)
        let recorder = RecordingSoundPlayer()
        let level0 = catalog.easy.level(at: 0)

        // First solve with 5 steps (insert a harmless extra move before/after? Use undo-free extra move)
        store.makePlayed(levelNumber: 0)
        store.saveSteps(levelNumber: 0, steps: 5)

        let vm = GameViewModel(
            level: level0,
            store: store,
            catalog: catalog,
            soundPlayer: recorder,
            animated: false
        )
        // Solve in 4 steps -> new best!
        vm.tapCell(col: 0, row: 4)
        vm.tapCell(col: 4, row: 0)
        vm.tapCell(col: 4, row: 4)
        vm.tapCell(col: 2, row: 2)

        XCTAssertTrue(vm.isWon)
        XCTAssertTrue(vm.isNewBest)
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 4)
    }

    func testGameViewModelPreviousNextNavigationAndLockedState() {
        let catalog = LevelCatalog.builtIn
        let store = ProgressStore(storageURL: nil)
        let recorder = RecordingSoundPlayer()
        let lockedLevel = catalog.easy.level(at: 10)

        let vm = GameViewModel(
            level: lockedLevel,
            store: store,
            catalog: catalog,
            soundPlayer: recorder,
            animated: false
        )
        XCTAssertTrue(vm.isLocked)
        vm.tapCell(col: 0, row: 0)
        XCTAssertEqual(vm.stepsUsed, 0)

        // Load Level 0 then navigate next/prev
        vm.loadLevel(catalog.easy.level(at: 0))
        XCTAssertFalse(vm.isLocked)
        XCTAssertFalse(vm.hasPreviousLevel)
        XCTAssertTrue(vm.hasNextLevel)

        XCTAssertTrue(vm.goToNextLevel())
        XCTAssertEqual(vm.level.indexInPack, 1)
        XCTAssertTrue(vm.hasPreviousLevel)
        XCTAssertTrue(vm.goToPreviousLevel())
        XCTAssertEqual(vm.level.indexInPack, 0)
        XCTAssertFalse(vm.goToPreviousLevel())
    }

    func testHintEngineFollowsKnownOptimalSolutionOnLevelZero() {
        let catalog = LevelCatalog.builtIn
        let level0 = catalog.easy.level(at: 0)
        level0.reset()

        let expected: [GridCoord] = [
            GridCoord(col: 0, row: 4), // A5
            GridCoord(col: 4, row: 0), // E1
            GridCoord(col: 4, row: 4), // E5
            GridCoord(col: 2, row: 2)  // C3
        ]

        for (idx, coord) in expected.enumerated() {
            let hint = FlowitHintEngine.nextHint(for: level0, catalog: catalog)
            XCTAssertEqual(hint, coord, "Mismatch at step \(idx)")
            let res = FlowitEngine.applyMove(on: level0, col: coord.col, row: coord.row)
            if idx < expected.count - 1 {
                if case .executed(_, let won) = res {
                    XCTAssertFalse(won)
                }
            } else {
                if case .executed(_, let won) = res {
                    XCTAssertTrue(won)
                }
            }
        }

        XCTAssertNil(FlowitHintEngine.nextHint(for: level0, catalog: catalog), "Solved board must return nil hint")
    }

    func testAppViewModelFullNavigationAndSettingsFlow() {
        let store = ProgressStore(storageURL: nil)
        let catalog = LevelCatalog.builtIn
        let recorder = RecordingSoundPlayer()
        let app = AppViewModel(
            store: store,
            catalog: catalog,
            soundPlayer: recorder,
            animated: false
        )

        XCTAssertEqual(app.screen, .mainMenu)

        // First Start goes to tutorial page 1
        app.tapStart()
        XCTAssertEqual(app.screen, .tutorial)
        XCTAssertEqual(app.tutorialPage, 1)

        // Next -> page 2 -> Next -> levelPackSelect & marks seen
        app.advanceTutorial()
        XCTAssertEqual(app.tutorialPage, 2)
        app.advanceTutorial()
        XCTAssertEqual(app.screen, .levelPackSelect)
        XCTAssertTrue(store.hasSeenTutorial)

        // Open Easy pack -> select Level 0 -> Game
        app.openPack(.easy)
        XCTAssertEqual(app.screen, .levelSelect(.easy))
        app.openLevel(catalog.easy.level(at: 0))
        XCTAssertEqual(app.screen, .game(levelNumber: 0))
        XCTAssertNotNil(app.gameViewModel)

        // Back from game -> levelSelect
        app.navigateBackFromGame()
        XCTAssertEqual(app.screen, .levelSelect(.easy))

        // Back -> levelPackSelect -> back -> mainMenu
        app.goBack()
        XCTAssertEqual(app.screen, .levelPackSelect)
        app.goBack()
        XCTAssertEqual(app.screen, .mainMenu)

        // Second Start skips tutorial
        app.tapStart()
        XCTAssertEqual(app.screen, .levelPackSelect)

        // Settings actions update store
        app.openSettings()
        XCTAssertEqual(app.screen, .settings)
        XCTAssertTrue(store.isVolumeOn)
        app.toggleVolume()
        XCTAssertFalse(store.isVolumeOn)
        let eventsAfterMute = recorder.playedEvents.count
        app.toggleHaptics()
        XCTAssertFalse(store.isHapticsOn)
        // Click sound should not be recorded when muted
        XCTAssertEqual(recorder.playedEvents.count, eventsAfterMute)

        app.cycleColorScheme()
        XCTAssertEqual(store.colorSchemeIndex, 1)

        app.openAbout()
        XCTAssertEqual(app.screen, .about)
        app.goBack()
        XCTAssertEqual(app.screen, .settings)
        app.goBack()
        XCTAssertEqual(app.screen, .mainMenu)
    }

    func testPackStatsCalculation() {
        let store = ProgressStore(storageURL: nil)
        let catalog = LevelCatalog.builtIn
        let app = AppViewModel(store: store, catalog: catalog, soundPlayer: RecordingSoundPlayer(), animated: false)

        let easy0 = catalog.easy.level(at: 0)
        store.makePlayed(levelNumber: easy0.number)
        store.saveSteps(levelNumber: easy0.number, steps: easy0.optimalSteps)

        let stats = app.packStats(for: .easy)
        XCTAssertEqual(stats.totalLevels, 58)
        XCTAssertEqual(stats.solvedLevels, 1)
        XCTAssertEqual(stats.perfectLevels, 1)
        XCTAssertEqual(stats.fiveBySixCount + stats.sixByEightCount, 58)
        XCTAssertEqual(stats.completionFraction, 1.0 / 58.0, accuracy: 0.0001)
    }

    func testAnimatedWaveCancellationOnRestartPreventsFalseWin() {
        let store = ProgressStore(storageURL: nil)
        let catalog = LevelCatalog.builtIn
        let recorder = RecordingSoundPlayer()
        let easy0 = catalog.easy.level(at: 0)
        let steps = FlowitEngine.parseSolution(easy0.solution)
        guard let firstMove = steps.first else {
            XCTFail("Easy level 0 must have a known solution")
            return
        }
        let vm = GameViewModel(
            level: easy0,
            store: store,
            catalog: catalog,
            soundPlayer: recorder,
            animated: true,
            hapticEnabledProvider: { false }
        )
        vm.tapCell(col: firstMove.coord.col, row: firstMove.coord.row)
        XCTAssertTrue(vm.isFilling)
        // Restarting mid-animation must cancel pending wave timers and NOT mark the level won
        vm.restart()
        XCTAssertFalse(vm.isFilling)
        XCTAssertFalse(vm.isWon)
        XCTAssertEqual(vm.stepsUsed, 0)
        XCTAssertFalse(store.isSolved(levelNumber: easy0.number))
    }

    func testAnimatedWaveCompletePendingAppliesRemainingWavesAndWins() {
        let store = ProgressStore(storageURL: nil)
        let catalog = LevelCatalog.builtIn
        let recorder = RecordingSoundPlayer()
        let easy0 = catalog.easy.level(at: 0)
        let steps = FlowitEngine.parseSolution(easy0.solution)
        XCTAssertFalse(steps.isEmpty)
        let vm = GameViewModel(
            level: easy0,
            store: store,
            catalog: catalog,
            soundPlayer: recorder,
            animated: true,
            hapticEnabledProvider: { false }
        )
        for move in steps {
            vm.tapCell(col: move.coord.col, row: move.coord.row)
            vm.completePendingAnimationIfNeeded()
        }
        XCTAssertFalse(vm.isFilling)
        XCTAssertTrue(vm.isWon)
        XCTAssertTrue(store.isSolved(levelNumber: easy0.number))
    }
}
