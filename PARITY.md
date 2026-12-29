<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Parity Mapping: Upstream Flowit (Android/Java) -> Flowit iOS (Swift/SwiftUI/AVFoundation)

Upstream repository: `https://github.com/Flowit-Game/Flowit`  
Upstream commit: `7a190a0edcb014bfb1c8a1b9bab79992c228449f` (`7a190a0`, tag `v4.4`)  
Upstream level data submodule `Flowit-Game/Levels` commit: `531089ef5154f057532d4a61093be5312666cd5f`  
Upstream Java LOC: **3,437–3,438 LOC**  
Target License: **GPL-3.0-only**

## Game Mechanics & Tile Types

| Upstream Mechanic | Java Implementation | Swift Counterpart | Parity Details |
| --- | --- | --- | --- |
| Board colors | `model/Color.java` | `Sources/FlowitCore/Models/Color.swift` (`FlowColor`) | Exact 6 cases: `DARK`, `GREEN`, `BLUE`, `ORANGE`, `RED`, `EMPTY`. |
| Tile modifiers | `model/Modifier.java` | `Sources/FlowitCore/Models/Color.swift` (`Modifier`) | All 17 modifiers (`DARK`, `GREEN`, `BLUE`, `ORANGE`, `RED`, `EMPTY`, `TRANSPARENT`, `FLOOD`, `BOMB`, `UP`, `RIGHT`, `LEFT`, `DOWN`, `ROTATE_UP`, `ROTATE_RIGHT`, `ROTATE_LEFT`, `ROTATE_DOWN`), `isRotating()`, `rotate()`. |
| Color <-> Modifier converter | `Converter.java` | `Sources/FlowitCore/Models/Color.swift` (`Modifier.from(color:)`, `Modifier.colorEquivalent`) | Exact 1-to-1 conversion for all 6 colors, `nil` for non-color modifiers. |
| Cell model | `model/Field.java` | `Sources/FlowitCore/Models/Field.swift` | Character parsing (`r/g/b/o/d/F/U/R/L/D/w/x/a/s/B/0/X`), `isVisited`, `clone()`. |
| Level parsing & reset | `model/Level.java` | `Sources/FlowitCore/Models/Level.swift` | Dimension detection (`6*8 -> 6x8`, else `5x6`), column-major `[col][row]` index `col + row * width`, immutable `originalMap` + mutable `map`, `reset()`, `unvisitAll()`, `fieldAt(x, y)`. |
| Level pack XML loader | `model/LevelPack.java` | `Sources/FlowitCore/Models/Level.swift`, `LevelCatalog.swift` | XMLParser parses all 4 packs (`levelsEasy.xml`, `levelsMedium.xml`, `levelsHard.xml`, `levelsCommunity.xml`), extracts `number`, `color`, `modifier`, `solution` (`optimalSteps = solution.split(",").length`), `author`. |
| Filler dispatcher | `filler/Filler.java` | `Sources/FlowitCore/Engine/Filler.swift` (`FillerPlanner`) | Dispatches on pre-rotation modifier: `FLOOD`, `BOMB`, directional `(0,-1)/(1,0)/(-1,0)/(0,1)` for both fixed and rotating arrows. |
| Flood fill (BFS) | `filler/FloodFiller.java` | `Sources/FlowitCore/Engine/Filler.swift` (`planFlood`) | Exact 4-directional BFS from origin; Pass 1 fills connected `EMPTY` cells with target color; if none filled, Pass 2 takes back connected target-color cells to `EMPTY`; 60 ms per BFS distance layer. |
| Directional fill | `filler/DirectionFiller.java` | `Sources/FlowitCore/Engine/Filler.swift` (`planDirection`) | Linear walk along `(dx, dy)` filling contiguous `EMPTY` cells; if none, reverse pass takes back contiguous target-color cells to `EMPTY`; 40 ms per cell. |
| Bomb fill (3x3) | `filler/BombFiller.java` | `Sources/FlowitCore/Engine/Filler.swift` (`planBomb`) | 3 waves: center (100 ms) -> 4 orthogonal neighbors (100 ms) -> 4 diagonal neighbors (100 ms); never overwrites `TRANSPARENT` walls. |
| Move execution & win check | `state/GameState.java` | `Sources/FlowitCore/Engine/FlowitEngine.swift`, `ViewModels/GameViewModel.swift` | Exact upstream ordering: determine `Filler` from pre-rotation modifier -> rotate origin cell if `isRotating` -> apply fill waves -> check win (`modifier.colorEquivalent != nil && color != colorEquivalent`). |
| Progression & unlock rules | `state/State.java` | `Sources/FlowitCore/Persistence/ProgressStore.swift` | `STEPS_NOT_SOLVED = 999`, `UNLOCK_NEXT_LEVELS = 5`, `isPlayable()` pack chain (Easy always, Medium needs Easy #0 solved, Hard/Community need Medium #0 solved), `saveSteps` strictly-improving best score, `isPerfect` check. |

## Screens & States

| Upstream State / Object | Swift Counterpart | Parity Notes |
| --- | --- | --- |
| `Main.java`, `GLRenderer.java`, `MyGLSurfaceView.java` | `Sources/FlowitApp/FlowitApp.swift`, `RootView.swift`, `Views/SharedComponents.swift` | App entry, state routing, color scheme switching, SwiftUI board rendering replacing OpenGL planes. |
| `state/MainMenuState.java` | `Views/MainMenuView.swift` | Flowit logo title, Start (routes to 2-page tutorial first time, then LevelPackSelect), Settings, How to Play, overall solved counter. |
| `state/TutorialState.java` | `Views/TutorialView.swift` | Exact 2-page tutorial flow: Page 1 "Fill all boxes with the color of their border", Page 2 "Special Boxes" (directional arrows, flood ring, bomb, rotating arrows). |
| `state/LevelPackSelectState.java` | `Views/LevelPackSelectView.swift` | All 4 packs (Easy 58, Medium 54, Hard 24, Community 58) with completion bars, optimal counts, and pack unlock enforcement. |
| `state/LevelSelectState.java` + `object/LevelList.java` | `Views/LevelSelectView.swift` | 3-column grid displaying 1-based level numbers, best steps, solved/perfect/locked states, and optimal step badges. |
| `state/GameState.java` + `object/LevelDrawer.java` + `object/Number.java` | `Views/GameView.swift`, `Views/TileView.swift` | Top bar with Back, Restart, Steps/Best/Optional counters, solved badge, Next button; responsive 5x6 / 6x8 board with animated fill feedback, undo, hint, prev/next, win dialog, locked overlay, restart wiggle. |
| `state/SettingsState.java` | `Views/SettingsView.swift` | Sound toggle (`volumeOn`), Color Scheme cycle (`colorschemeIndex` 0/1), Tutorial link, Reset Progress, Haptics, About & License entry. |
| `animation/*.java` | `GameViewModel.swift`, `GameView.swift` (`WiggleModifier`, SwiftUI spring/easeInOut animations) | Wave fill feedback, touched cell pulse, solved badge scale, win overlay transition, restart wiggle (0.95 -> 1.0). |
| `SoundPool.java` + `res/raw/*.wav` | `Sources/FlowitCore/Audio/FlowitSoundPlayer.swift`, `Resources/Sounds/{click,fill,won}.wav` | Exact upstream WAV files copied verbatim; played via `AVAudioPlayer` respecting `volumeOn`. |
| `res/drawable-nodpi/texture_colorscheme_{0,1}.png` | `Sources/FlowitCore/Theme/FlowitTheme.swift`, `Views/TileView.swift`, `Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png` | Exact RGB palette sampled from both upstream textures (Classic & Colorblind); AppIcon generated opaque 1024x1024 PNG. |
| `util/ScrollHelper.java` | SwiftUI `ScrollView` + saved per-pack scroll offsets in `ProgressStore` | Vertical scrolling for packs with persistence. |
| `state/ExitState.java` | Not applicable on iOS (Apple HIG prohibits programmatic exit); Main Menu remains root | Documented intentional platform adaptation. |

## Level Packs (194 Total Levels)

| Pack | Upstream XML | Levels | With Known Solutions | Dimensions | Verified Replay |
| --- | --- | ---: | ---: | --- | --- |
| Easy | `levelsEasy.xml` | 58 | 58 | 5x6 (53), 6x8 (5) | 58/58 solved |
| Medium | `levelsMedium.xml` | 54 | 50 | 5x6 (35), 6x8 (19) | 50/50 solved |
| Hard | `levelsHard.xml` | 24 | 16 | 5x6 (12), 6x8 (12) | 16/16 solved |
| Community | `levelsCommunity.xml` | 58 | 44 | 5x6 (33), 6x8 (25) | 44/44 solved |
| **Total** | **4 packs** | **194** | **168** | **5x6 (133), 6x8 (61)** | **168/168 verified** |

Note: All 168 upstream solutions cited in the XML level files were replayed through the iOS `FlowitEngine` in `LevelPackTests.testAllUpstreamKnownSolutionsReplayAndSolveCleanly` and pass 168/168. One community author name (`Julietta`) was transliterated from Cyrillic in the copied `levelsCommunity.xml` to adhere to the repository's English-only policy while preserving all puzzle layouts and solutions verbatim.

## Test Coverage

- `Tests/FlowitTests/EngineTests.swift`: Tile parsing, modifier rotation cycle, color converter, FloodFiller forward/reverse, DirectionalFiller forward/reverse, BombFiller 3x3 & wall skipping, Rotating fill-before-rotate order, win condition, Level 0 playthrough.
- `Tests/FlowitTests/LevelPackTests.swift`: Exact 4-pack counts (58+54+24+58=194), structural validation of all 194 levels, 168/168 downstream solution replay verification, both board dimensions, malformed XML error handling.
- `Tests/FlowitTests/ProgressionAndPersistenceTests.swift`: `UNLOCK_NEXT_LEVELS = 5` throttling, pack gating chain, strict better-step saving, perfect star logic, JSON disk round-trip, color scheme cycling & fallback, reset semantics, exact upstream palette hex values.
- `Tests/FlowitTests/ViewModelAndHintTests.swift`: `GameViewModel` playthrough, undo, restart, win, new-best detection, sound cues, locked state, level navigation, `FlowitHintEngine` step-by-step on Level 0, `AppViewModel` full navigation & settings flow, pack stats.
- `UITests/FlowitUITests/FlowitUITests.swift`: Real Simulator XCUITests covering Main Menu -> 2-page Tutorial -> Level Pack Select, opening Easy Pack -> Level 1 -> solving all 4 optimal moves -> Win dialog -> Next Level, undo/restart/hint controls, Settings toggles & color scheme, and About & License screen.
