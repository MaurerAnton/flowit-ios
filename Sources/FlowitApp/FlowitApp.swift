// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

@main
struct FlowitApp: App {
    @StateObject private var appViewModel: AppViewModel

    init() {
        let args = ProcessInfo.processInfo.arguments
        let isUITest = args.contains("--ui-test")
        let fastUI = args.contains("--ui-test-fast")
        let screen: AppScreen = fastUI ? .levelPackSelect : .mainMenu

        let store: ProgressStore
        if isUITest {
            store = ProgressStore(storageURL: nil)
            if args.contains("--ui-test-unlock-all") {
                for level in LevelCatalog.builtIn.allLevels {
                    store.makePlayed(levelNumber: level.number)
                    if level.optimalSteps > 0 {
                        store.saveSteps(levelNumber: level.number, steps: level.optimalSteps)
                    }
                }
            }
            store.hasSeenTutorial = fastUI
        } else {
            store = ProgressStore.defaultStore()
        }

        _appViewModel = StateObject(wrappedValue: AppViewModel(
            store: store,
            catalog: .builtIn,
            soundPlayer: FlowitSoundPlayer(),
            animated: !fastUI,
            initialScreen: screen
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appViewModel)
                .preferredColorScheme(.light)
        }
    }
}
