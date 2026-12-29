<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Flowit iOS

Native iOS (Swift + SwiftUI + AVFoundation) port of [Flowit](https://github.com/Flowit-Game/Flowit) by ByteHamster and Flowit contributors.

## Features

- **100% Faithful Flowit Gameplay Engine**: Exact port of `Field`, `Modifier`, `Level`, `FillerPlanner`, `FlowitEngine`, `FloodFiller`, `DirectionFiller`, and `BombFiller` — including exact BFS flood fill, reverse fill-to-white fallback, directional arrows, 3x3 bomb fill that skips transparent walls, and rotating tiles that execute before rotating clockwise (`ROTATE_UP -> ROTATE_RIGHT -> ROTATE_DOWN -> ROTATE_LEFT`).
- **All 194 Upstream Levels**: All four built-in level packs from the upstream `Flowit-Game/Levels` submodule (`levelsEasy.xml`: 58 levels, `levelsMedium.xml`: 54 levels, `levelsHard.xml`: 24 levels, `levelsCommunity.xml`: 58 levels) with exact 5x6 and 6x8 layouts, optimal step budgets, community authors, and known optimal solutions.
- **Smooth SwiftUI Presentation**: Tile rendering matching the upstream color and modifier planes, animated fill feedback, wiggle animation on restart, live steps / best / optimal counters, solved and optimal star badges, win dialog with Next Level / Replay, and locked-level overlay.
- **Undo, Restart & Hint**: Full snapshot-based Undo stack, instant board Restart, and deterministic Hint engine that follows known optimal solutions when aligned and falls back to bounded search.
- **Audio & Haptics**: Upstream `click.wav`, `fill.wav`, and `won.wav` PCM audio assets played via `AVAudioPlayer` with safe Simulator handling, volume mute toggle, and tactile haptic feedback on real devices.
- **Color Schemes**: Classic and Colorblind-friendly palette matching exact colors sampled from upstream `texture_colorscheme_0.png` and `texture_colorscheme_1.png`.
- **Progress Persistence**: JSON persistence for solved levels, best step counts, pack scroll offsets, tutorial state, and settings; faithful `UNLOCK_NEXT_LEVELS = 5` progression unlocking and pack gates (Easy -> Medium -> Hard/Community).
- **Complete Screens**: Main Menu, 2-page How to Play Tutorial, Level Pack Selector, Level Grid with completion/optimal/lock badges, Game Board, Settings (Sound, Haptics, Color Scheme, Reset Progress), and About & License.

## Architecture

- `FlowitCore` (static library): Models, XML level loader, Filler planner, deterministic engine, hint engine, persistence store, AVAudioPlayer wrapper, color schemes, and `GameViewModel` / `AppViewModel`.
- `FlowitApp` (SwiftUI application): `FlowitApp`, `RootView`, `MainMenuView`, `TutorialView`, `LevelPackSelectView`, `LevelSelectView`, `GameView`, `TileView`, `SettingsView`, `AboutView`.
- `FlowitTests`: Comprehensive unit and integration tests (engine mechanics, all 194 levels, all 168 known solutions replay verification, progression, persistence, hints, view models).
- `FlowitUITests`: End-to-end XCUITests on iOS Simulator (tutorial, pack selection, Level 1 full solution playthrough & win dialog, undo/restart/hint, settings, about).

## License

Licensed under **GPL-3.0-only**. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
