<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Flowit Web PWA

Installable offline Progressive Web App (PWA) port of **Flowit** (`Flowit-Game/Flowit`, `GPL-3.0-only`).

## Features

- All **194 upstream levels** across 4 packs (58 Easy, 54 Medium, 24 Hard, 58 Community) loaded directly from verbatim XML files
- Faithful flood-fill (with reverse take-back fallback), directional fill, 3x3 bomb fill skipping transparent walls, and clockwise-then-fill rotating tiles
- Wave-by-wave animated fill timing (60ms flood layers, 40ms direction steps, 100ms bomb stages) with safe restart cancellation
- Undo, Restart, deterministic Hint engine (known optimal solution prefix + bounded beam search), and Prev/Next level navigation
- Classic & Colorblind color schemes, 2-page tutorial, pack progression gates, and `localStorage` persistence
- Real upstream 3 WAV sounds played via Web Audio API, Level Editor link, and installable PWA Service Worker cache

## Development & Verification

```bash
cd web
npm ci
npm run typecheck
npm run test -- --run --coverage
npm run build
npm run test:e2e
```

```bash
python3 tools/web_tidy.py --spdx GPL-3.0-only --max-swift-loc 4706 --min-ratio 0.55
```
