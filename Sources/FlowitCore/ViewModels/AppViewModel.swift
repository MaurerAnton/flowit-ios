// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Combine
import Foundation
import SwiftUI

/// Navigation destinations mirroring all upstream states in `com.bytehamster.flowitgame.state`.
public enum AppScreen: Equatable, Hashable {
    case mainMenu
    case tutorial
    case levelPackSelect
    case levelSelect(PackID)
    case game(levelNumber: Int)
    case settings
    case about
}

/// Root application state coordinator mirroring `Main.java` + `State` transitions.
public final class AppViewModel: ObservableObject {
    @Published public var screen: AppScreen = .mainMenu
    @Published public var selectedPack: PackID = .easy
    @Published public var gameViewModel: GameViewModel?
    @Published public var tutorialPage: Int = 1

    public let store: ProgressStore
    public let catalog: LevelCatalog
    public let soundPlayer: SoundPlaying
    public let animatedGameplay: Bool

    private var storeCancellable: AnyCancellable?

    public init(
        store: ProgressStore? = nil,
        catalog: LevelCatalog? = nil,
        soundPlayer: SoundPlaying? = nil,
        animated: Bool = true,
        initialScreen: AppScreen = .mainMenu
    ) {
        self.store = store ?? ProgressStore.defaultStore()
        self.catalog = catalog ?? .builtIn
        self.soundPlayer = soundPlayer ?? FlowitSoundPlayer()
        self.animatedGameplay = animated
        self.gameViewModel = nil
        self.screen = initialScreen
        self.soundPlayer.preload()

        self.storeCancellable = self.store.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    public var colorScheme: FlowitColorScheme {
        FlowitColorScheme.scheme(at: store.colorSchemeIndex)
    }

    public func packStats(for packID: PackID) -> PackStats {
        let pack = catalog.pack(for: packID)
        var fiveBySix = 0
        var sixByEight = 0
        for level in pack.levels {
            if level.width == 6 && level.height == 8 {
                sixByEight += 1
            } else {
                fiveBySix += 1
            }
        }
        return PackStats(
            packID: packID,
            totalLevels: pack.size,
            solvedLevels: store.solvedCount(in: pack),
            perfectLevels: store.perfectCount(in: pack),
            fiveBySixCount: fiveBySix,
            sixByEightCount: sixByEight
        )
    }

    // MARK: - Navigation Actions

    /// Port of `MainMenuState`: first launch goes through the 2-page tutorial before pack selection;
    /// once tutorial is seen (or Level 0 solved), Start opens LevelPackSelect.
    public func tapStart() {
        playClick()
        if store.hasSeenTutorial || store.isSolved(levelNumber: 0) {
            screen = .levelPackSelect
        } else {
            tutorialPage = 1
            screen = .tutorial
        }
    }

    public func openTutorial() {
        playClick()
        tutorialPage = 1
        screen = .tutorial
    }

    public func advanceTutorial() {
        playClick()
        if tutorialPage == 1 {
            tutorialPage = 2
        } else {
            store.hasSeenTutorial = true
            screen = .levelPackSelect
        }
    }

    public func skipTutorial() {
        playClick()
        store.hasSeenTutorial = true
        screen = .levelPackSelect
    }

    public func openSettings() {
        playClick()
        screen = .settings
    }

    public func openAbout() {
        playClick()
        screen = .about
    }

    public func openPack(_ packID: PackID) {
        playClick()
        selectedPack = packID
        screen = .levelSelect(packID)
    }

    public func openLevel(_ level: Level) {
        playClick()
        selectedPack = level.packID
        let vm = GameViewModel(
            level: level,
            store: store,
            catalog: catalog,
            soundPlayer: soundPlayer,
            animated: animatedGameplay
        )
        gameViewModel = vm
        screen = .game(levelNumber: level.number)
    }

    public func goBack() {
        playClick()
        switch screen {
        case .mainMenu:
            break
        case .tutorial:
            screen = .mainMenu
        case .levelPackSelect:
            screen = .mainMenu
        case .levelSelect:
            screen = .levelPackSelect
        case .game:
            screen = .levelSelect(selectedPack)
        case .settings:
            screen = .mainMenu
        case .about:
            screen = .settings
        }
    }

    public func navigateBackFromGame() {
        playClick()
        screen = .levelSelect(selectedPack)
    }

    public func navigatePreviousLevelInGame() {
        guard let vm = gameViewModel else {
            screen = .levelSelect(selectedPack)
            return
        }
        if !vm.goToPreviousLevel() {
            playClick()
            screen = .levelSelect(selectedPack)
        }
    }

    public func navigateNextLevelInGame() {
        guard let vm = gameViewModel else {
            screen = .levelSelect(selectedPack)
            return
        }
        if !vm.goToNextLevel() {
            playClick()
            screen = .levelSelect(selectedPack)
        }
    }

    // MARK: - Settings Actions

    public func toggleVolume() {
        store.isVolumeOn.toggle()
        playClick()
    }

    public func toggleHaptics() {
        store.isHapticsOn.toggle()
        playClick()
    }

    public func cycleColorScheme() {
        playClick()
        store.cycleColorScheme()
    }

    public func resetAllProgress() {
        playClick()
        store.resetAllProgress()
    }

    public func resetAllData() {
        playClick()
        store.resetAll()
    }

    private func playClick() {
        soundPlayer.play(.click, enabled: store.isVolumeOn)
    }
}
