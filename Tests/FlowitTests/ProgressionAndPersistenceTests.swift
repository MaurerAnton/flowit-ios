// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import XCTest
@testable import FlowitCore

final class ProgressionAndPersistenceTests: XCTestCase {

    func testUnlockThrottlingRulesMatchUpstreamStateJs() {
        let catalog = LevelCatalog.builtIn
        let store = ProgressStore(storageURL: nil)

        // Easy level 0 is always playable
        XCTAssertTrue(store.isPlayable(catalog.easy.level(at: 0), catalog: catalog))
        // Easy levels 1..6 are locked initially (UNLOCK_NEXT_LEVELS = 5)
        for i in 1...5 {
            XCTAssertTrue(store.isPlayable(catalog.easy.level(at: i), catalog: catalog), "Easy index \(i) should be unlocked within 5 ahead of solved")
        }
        // Easy level index 6 requires level 5 to be solved (because loop checks 0...5)
        XCTAssertFalse(store.isPlayable(catalog.easy.level(at: 6), catalog: catalog))

        // Medium level 0 locked until Easy level 0 solved
        XCTAssertFalse(store.isPlayable(catalog.medium.level(at: 0), catalog: catalog))
        store.makePlayed(levelNumber: catalog.easy.level(at: 0).number)
        XCTAssertTrue(store.isPlayable(catalog.medium.level(at: 0), catalog: catalog))

        // Hard and Community level 0 locked until Medium level 0 solved
        XCTAssertFalse(store.isPlayable(catalog.hard.level(at: 0), catalog: catalog))
        XCTAssertFalse(store.isPlayable(catalog.community.level(at: 0), catalog: catalog))
        store.makePlayed(levelNumber: catalog.medium.level(at: 0).number)
        XCTAssertTrue(store.isPlayable(catalog.hard.level(at: 0), catalog: catalog))
        XCTAssertTrue(store.isPlayable(catalog.community.level(at: 0), catalog: catalog))
    }

    func testSaveStepsOnlyKeepsStrictlyBetterScoreAndPerfectStar() {
        let level = Level(
            indexInPack: 0,
            number: 0,
            packID: .easy,
            color: "b0ooo b0000 b0r0g b0r0g b0r0g 00000",
            modifier: "0X00O 0XXXX 0XDX0 0X0X0 UX0XU XXXXX",
            optimalSteps: 4
        )
        let store = ProgressStore(storageURL: nil)
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 999)
        XCTAssertFalse(store.isPerfect(level))

        store.makePlayed(levelNumber: 0)
        XCTAssertTrue(store.isSolved(levelNumber: 0))
        XCTAssertFalse(store.isPerfect(level))

        store.saveSteps(levelNumber: 0, steps: 6)
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 6)
        XCTAssertFalse(store.isPerfect(level))

        // Worse score must not overwrite
        store.saveSteps(levelNumber: 0, steps: 9)
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 6)

        // Optimal score marks perfect
        store.saveSteps(levelNumber: 0, steps: 4)
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 4)
        XCTAssertTrue(store.isPerfect(level))

        // Even better score still keeps perfect
        store.saveSteps(levelNumber: 0, steps: 3)
        XCTAssertEqual(store.loadSteps(levelNumber: 0), 3)
        XCTAssertTrue(store.isPerfect(level))
    }

    func testDiskPersistenceRoundTrip() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("flowit-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let fileURL = tmpDir.appendingPathComponent("progress.json")

        let store1 = ProgressStore(storageURL: fileURL)
        store1.makePlayed(levelNumber: 0)
        store1.saveSteps(levelNumber: 0, steps: 4)
        store1.saveScrollOffset(123.5, for: .easy)
        store1.isVolumeOn = false
        store1.isHapticsOn = false
        store1.colorSchemeIndex = 1
        store1.hasSeenTutorial = true

        let store2 = ProgressStore(storageURL: fileURL)
        XCTAssertTrue(store2.isSolved(levelNumber: 0))
        XCTAssertEqual(store2.loadSteps(levelNumber: 0), 4)
        XCTAssertEqual(store2.scrollOffset(for: .easy), 123.5)
        XCTAssertFalse(store2.isVolumeOn)
        XCTAssertFalse(store2.isHapticsOn)
        XCTAssertEqual(store2.colorSchemeIndex, 1)
        XCTAssertTrue(store2.hasSeenTutorial)
    }

    func testColorSchemeCyclingAndResetBehavior() {
        let store = ProgressStore(storageURL: nil)
        XCTAssertEqual(store.colorSchemeIndex, 0)
        XCTAssertEqual(store.solvedCount(in: LevelCatalog.builtIn.easy), 0)

        store.cycleColorScheme()
        XCTAssertEqual(store.colorSchemeIndex, 1)
        store.cycleColorScheme()
        XCTAssertEqual(store.colorSchemeIndex, 0)

        store.colorSchemeIndex = 99
        XCTAssertEqual(store.colorSchemeIndex, 0, "Invalid scheme index falls back to 0 like GLRenderer.setColorscheme")

        store.isVolumeOn = false
        store.makePlayed(levelNumber: 0)
        store.resetAllProgress()
        XCTAssertFalse(store.isSolved(levelNumber: 0))
        XCTAssertFalse(store.isVolumeOn, "resetAllProgress preserves preferences")

        store.resetAll()
        XCTAssertTrue(store.isVolumeOn, "resetAll restores default preferences")
    }

    func testThemeExactUpstreamPaletteValues() {
        let classic = FlowitColorScheme.scheme(at: 0)
        XCTAssertEqual(classic.name, "Classic")
        XCTAssertFalse(classic.isColorblind)
        XCTAssertEqual(classic.darkHex, 0x7D6A6C)
        XCTAssertEqual(classic.greenHex, 0x689F38)
        XCTAssertEqual(classic.blueHex, 0x68A6E5)
        XCTAssertEqual(classic.orangeHex, 0xF6CA18)
        XCTAssertEqual(classic.redHex, 0xF51518)

        let cb = FlowitColorScheme.scheme(at: 1)
        XCTAssertEqual(cb.name, "Colorblind")
        XCTAssertTrue(cb.isColorblind)
        XCTAssertEqual(cb.darkHex, 0x9B9B9B)
        XCTAssertEqual(cb.greenHex, 0x005585)
        XCTAssertEqual(cb.blueHex, 0x59BBF2)
        XCTAssertEqual(cb.orangeHex, 0xF6CA18)
        XCTAssertEqual(cb.redHex, 0xBF4B00)

        // Out-of-range index returns Classic
        XCTAssertEqual(FlowitColorScheme.scheme(at: -1).name, "Classic")
        XCTAssertEqual(FlowitColorScheme.scheme(at: 42).name, "Classic")
    }
}
