// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppViewModel

    private var scheme: FlowitColorScheme {
        app.colorScheme
    }

    var body: some View {
        ZStack {
            scheme.backgroundColor
                .ignoresSafeArea()

            switch app.screen {
            case .mainMenu:
                MainMenuView()
                    .transition(.opacity)
            case .tutorial:
                TutorialView()
                    .transition(.opacity)
            case .levelPackSelect:
                LevelPackSelectView()
                    .transition(.opacity)
            case .levelSelect(let packID):
                LevelSelectView(packID: packID)
                    .transition(.opacity)
            case .game:
                GameHostView()
                    .transition(.opacity)
            case .settings:
                SettingsView()
                    .transition(.opacity)
            case .about:
                AboutView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: app.screen)
    }
}
