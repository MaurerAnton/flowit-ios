<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Flowit Web PWA Parity Matrix

- Upstream Android repo: `Flowit-Game/Flowit` (`GPL-3.0-only`)
- iOS Swift reference port: `Sources/FlowitCore/` + `Sources/FlowitApp/` (4,706 source LOC)
- Web PWA implementation: `web/src/core/` + `web/src/ui/`

| Swift / Android Module | Web TypeScript Module | Status |
|---|---|---|
| `Color.swift`, `Field.swift`, `Level.swift`, `LevelCatalog.swift` | `web/src/core/models.ts` + `web/public/levels/*.xml` (4 files) | Complete: all 194 upstream levels (58 Easy, 54 Medium, 24 Hard, 58 Community), 5x6 and 6x8 grids, 17 modifiers, XML parser |
| `Filler.swift` | `web/src/core/filler.ts` | Complete: exact BFS `FloodFiller` (EMPTY->color + reverse color->EMPTY fallback), `DirectionFiller` (40ms), `BombFiller` 3x3 skipping transparent (100ms), rotation before fill |
| `FlowitEngine.swift` + `FlowitHintEngine.swift` | `web/src/core/engine.ts` | Complete: move execution, win check, solution notation parser, known-solution prefix + bounded beam-search hint engine |
| `ProgressStore.swift` | `web/src/core/progressStore.ts` | Complete: 194-level progress, `STEPS_NOT_SOLVED=999`, `UNLOCK_NEXT_LEVELS=5`, pack gates, per-pack scroll offsets, tutorial flag, volume/haptics/colorScheme persistence |
| `FlowitTheme.swift` | `web/src/core/theme.ts` | Complete: Classic & Colorblind palettes matching exact upstream hex colors |
| `GameViewModel.swift` + `AppViewModel.swift` | `web/src/core/gameViewModel.ts` | Complete: true wave-by-wave fill animation (60/40/100ms delays) with safe restart cancellation, undo stack, restart wiggle, hints, win/new-best persistence, full navigation state machine |
| `GameView` / `MainMenuView` / `TutorialView` / `LevelPackSelectView` / `LevelSelectView` / `SettingsView` / `AboutView` | `web/src/ui/app.ts` + `web/src/styles.css` + WebAudio 3 WAV sounds | Complete: all screens, 2-page tutorial, pack progress bars, 3-col level grid, interactive game board with modifier symbols & hint highlight, win/locked overlays, undo/restart/hint/prev/next, settings & Level Editor link, About |
| PWA App Shell | `web/manifest.webmanifest` + `web/public/sw.js` + icons | Complete: installable offline PWA caching app shell, icons, all 4 XML level packs, and all 3 WAV sounds |
