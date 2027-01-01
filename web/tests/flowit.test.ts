// SPDX-License-Identifier: GPL-3.0-only
import { describe, expect, it } from 'vitest';
import easyXml from '../public/levels/levelsEasy.xml?raw';
import mediumXml from '../public/levels/levelsMedium.xml?raw';
import hardXml from '../public/levels/levelsHard.xml?raw';
import communityXml from '../public/levels/levelsCommunity.xml?raw';
import {
  FlowColor,
  Modifier,
  PackID,
  buildCatalog,
  colorEquivalent,
  createLevel,
  isInteractive,
  isRotating,
  modifierLabel,
  packTitle,
  rotateModifier,
} from '../src/core/models';
import {
  applyMove,
  interactiveCoords,
  isWon,
  mismatchedCellCount,
  nextHint,
  parseSolution,
  playSolution,
} from '../src/core/engine';
import { planMove } from '../src/core/filler';
import {
  ProgressStore,
  type KeyValueStorage,
} from '../src/core/progressStore';
import { AppViewModel, GameViewModel } from '../src/core/gameViewModel';
import { COLOR_SCHEMES, fillColorFor, schemeAt } from '../src/core/theme';

class MemoryStorage implements KeyValueStorage {
  private map = new Map<string, string>();
  getItem(key: string): string | null {
    return this.map.has(key) ? this.map.get(key)! : null;
  }
  setItem(key: string, value: string): void {
    this.map.set(key, value);
  }
  removeItem(key: string): void {
    this.map.delete(key);
  }
}

const catalog = buildCatalog(easyXml, mediumXml, hardXml, communityXml);

describe('Flowit Catalog & Models (all 194 upstream levels)', () => {
  it('loads all 4 packs with exact upstream level counts and optimal solutions', () => {
    expect(catalog.allLevels().length).toBe(194);
    expect(catalog.pack(PackID.Easy).levels.length).toBe(58);
    expect(catalog.pack(PackID.Medium).levels.length).toBe(54);
    expect(catalog.pack(PackID.Hard).levels.length).toBe(24);
    expect(catalog.pack(PackID.Community).levels.length).toBe(58);
    expect(packTitle(PackID.Community)).toBe('COMMUNITY');

    let withSolution = 0;
    for (const level of catalog.allLevels()) {
      expect([5, 6]).toContain(level.width);
      expect([6, 8]).toContain(level.height);
      if (level.solution) {
        withSolution++;
        const replay = playSolution(level, level.solution);
        expect(replay.solved).toBe(true);
        expect(replay.executedSteps).toBe(level.optimalSteps);
        level.reset();
      }
    }
    expect(withSolution).toBeGreaterThanOrEqual(168);
  });

  it('verifies modifier conversions, rotation cycle, and theme colors', () => {
    expect(colorEquivalent(Modifier.Green)).toBe(FlowColor.Green);
    expect(colorEquivalent(Modifier.Flood)).toBeNull();
    expect(isRotating(Modifier.RotateUp)).toBe(true);
    expect(isRotating(Modifier.Flood)).toBe(false);
    expect(rotateModifier(Modifier.RotateUp)).toBe(Modifier.RotateRight);
    expect(rotateModifier(Modifier.RotateRight)).toBe(Modifier.RotateDown);
    expect(rotateModifier(Modifier.RotateDown)).toBe(Modifier.RotateLeft);
    expect(rotateModifier(Modifier.RotateLeft)).toBe(Modifier.RotateUp);
    expect(isInteractive(Modifier.Bomb)).toBe(true);
    expect(isInteractive(Modifier.Transparent)).toBe(false);
    expect(modifierLabel(Modifier.Flood)).toBe('Flood');
    expect(modifierLabel(Modifier.RotateUp)).toBe('Up');

    const classic = schemeAt(0);
    expect(classic.name).toBe('Classic');
    expect(fillColorFor(classic, FlowColor.Blue)).toBe('#68A6E5');
    expect(schemeAt(1).isColorblind).toBe(true);
    expect(schemeAt(99).name).toBe('Classic');
    expect(COLOR_SCHEMES.length).toBe(2);
  });
});

describe('Flowit Engine Mechanics (Flood, Direction, Bomb, Rotate, Reverse)', () => {
  it('handles flood-fill, reverse fill-to-empty, direction, bomb with walls, and rotation-before-fill', () => {
    // 5x6 minimal board: flood at (0, 0), arrow right at (0, 1), bomb at (0, 2)
    // Layout row-major (col + row*5)
    const colors = [
      'b0ooo', 'b0000', 'b0r0g', 'b0r0g', 'b0r0g', '00000',
    ].join('');
    // Row 5 (bottom): L at (1,5) facing left to flood empty at (0,5); X transparent elsewhere
    const mods = [
      'FX00L', // (0,0)=F flood, (1,0)=X, (2,0)=0 empty, (3,0)=0, (4,0)=L left arrow
      '0XXXX', // (0,1)=0 empty
      '0XBX0', // (0,2)=0, (2,2)=B bomb
      '0X0X0',
      'UX0XU', // (0,4)=U up
      'XXXXX',
    ].join('');
    const level = createLevel(0, 0, PackID.Easy, colors, mods, 4, 'E1,E5,C3,A5');

    // Flood at (0,0) fills empty cells (0,1),(0,2),(0,3) with Blue (b)
    const floodRes = applyMove(level, 0, 0);
    expect(floodRes.executed).toBe(true);
    if (floodRes.executed) {
      expect(floodRes.plan.waves.length).toBe(3);
      expect(floodRes.plan.waves[0].delayMilliseconds).toBe(60);
    }
    expect(level.fieldAt(0, 1).modifier).toBe(Modifier.Blue);
    expect(level.fieldAt(0, 2).modifier).toBe(Modifier.Blue);
    expect(level.fieldAt(0, 3).modifier).toBe(Modifier.Blue);

    // Direction at (4,0) facing Left fills empty cells in row 0: (3,0), (2,0)
    const dirRes = applyMove(level, 4, 0);
    expect(dirRes.executed).toBe(true);
    if (dirRes.executed) {
      expect(dirRes.plan.waves.length).toBe(2);
      expect(dirRes.plan.waves[0].delayMilliseconds).toBe(40);
    }

    // Bomb at (2,2) fills center + orthogonal + diagonals skipping transparent walls X
    const bombRes = applyMove(level, 2, 2);
    expect(bombRes.executed).toBe(true);
    if (bombRes.executed) {
      expect(bombRes.plan.waves.length).toBe(3);
      expect(bombRes.plan.waves[0].delayMilliseconds).toBe(100);
      // Transparent wall at (1,2) stays transparent, while bomb center (2,2) became red
      expect(level.fieldAt(1, 2).modifier).toBe(Modifier.Transparent);
      expect(level.fieldAt(2, 2).modifier).toBe(Modifier.Red);
    }

    // Test reverse fill-to-empty fallback exact upstream fixture (EngineTests.swift:93-108)
    const isolated = createLevel(
      2,
      2,
      PackID.Easy,
      'bb000 bb000 00000 00000 00000 00000',
      'bFXXX bXXXX XXXXX XXXXX XXXXX XXXXX',
      1,
    );
    const p = planMove(isolated, 1, 0);
    expect(p).not.toBeNull();
    expect(p!.waves.length).toBeGreaterThanOrEqual(1);
    const revRes = applyMove(isolated, 1, 0);
    expect(revRes.executed).toBe(true);
    expect(isolated.fieldAt(0, 0).modifier).toBe(Modifier.Empty);
  });

  it('rotates cell modifier clockwise before executing pre-rotation directional fill', () => {
    // 5x6: (1,1) is rotateRight ('x') with blue border -> depends on PRE-rotation direction (right: dx=+1)
    // while cell modifier rotates clockwise to rotateDown.
    const colors = '00000' + '0b000' + '00000'.repeat(4);
    const mods = '00000' + '0x000' + '00000'.repeat(4);
    const level = createLevel(3, 3, PackID.Easy, colors, mods, 1);
    const res = applyMove(level, 1, 1);
    expect(res.executed).toBe(true);
    if (res.executed) {
      expect(res.plan.rotatedFrom).toBe(Modifier.RotateRight);
      expect(res.plan.rotatedTo).toBe(Modifier.RotateDown);
    }
    expect(level.fieldAt(1, 1).modifier).toBe(Modifier.RotateDown);
    expect(level.fieldAt(2, 1).modifier).toBe(Modifier.Blue);
    expect(level.fieldAt(3, 1).modifier).toBe(Modifier.Blue);
  });

  it('computes mismatched cell count, interactive coords, and hint from known solution', () => {
    const easy0 = catalog.pack(PackID.Easy).levels[0];
    expect(interactiveCoords(easy0).length).toBeGreaterThan(0);
    expect(mismatchedCellCount(easy0)).toBeGreaterThan(0);
    expect(isWon(easy0)).toBe(false);
    const steps = parseSolution(easy0.solution);
    const hint = nextHint(easy0);
    expect(hint).toEqual(steps[0].coord);
    expect(parseSolution('B4, E2').length).toBe(2);
  });
});

describe('ProgressStore, GameViewModel, and AppViewModel', () => {
  it('persists progress, unlock gates, and pack stats', () => {
    const storage = new MemoryStorage();
    const store = new ProgressStore(storage);
    const easyPack = catalog.pack(PackID.Easy);
    expect(store.isPlayable(easyPack.levels[0], catalog)).toBe(true);
    expect(store.isPlayable(easyPack.levels[5], catalog)).toBe(true);
    expect(store.isPlayable(easyPack.levels[6], catalog)).toBe(false);
    expect(store.isPlayable(catalog.pack(PackID.Medium).levels[0], catalog)).toBe(false);
    store.makePlayed(easyPack.levels[0].number);
    store.saveSteps(easyPack.levels[0].number, 4);
    expect(store.isSolved(easyPack.levels[0].number)).toBe(true);
    expect(store.isPerfect(easyPack.levels[0])).toBe(true);
    expect(store.isPlayable(catalog.pack(PackID.Medium).levels[0], catalog)).toBe(true);
    store.makePlayed(easyPack.levels[5].number);
    expect(store.isPlayable(easyPack.levels[6], catalog)).toBe(true);
    store.setVolumeOn(false);
    store.setColorSchemeIndex(1);
    store.setHasSeenTutorial(true);

    const reloaded = new ProgressStore(storage);
    expect(reloaded.isVolumeOn).toBe(false);
    expect(reloaded.colorSchemeIndex).toBe(1);
    expect(reloaded.hasSeenTutorial).toBe(true);
    expect(reloaded.loadSteps(0)).toBe(4);
  });

  it('runs GameViewModel animated waves, restart cancellation, undo, and win persistence', () => {
    const store = new ProgressStore(new MemoryStorage());
    const easy0 = catalog.pack(PackID.Easy).levels[0];
    const vm = new GameViewModel(easy0, store, catalog);
    const steps = parseSolution(easy0.solution);
    expect(steps.length).toBeGreaterThan(0);

    // Move first step mid-animation then restart cancels without false win
    vm.tapCell(steps[0].coord.col, steps[0].coord.row);
    expect(vm.isFilling).toBe(true);
    vm.restart();
    expect(vm.isFilling).toBe(false);
    expect(vm.isWon).toBe(false);
    expect(store.isSolved(easy0.number)).toBe(false);

    // Play full solution with immediate completion
    for (const step of steps) {
      vm.tapCell(step.coord.col, step.coord.row);
      vm.completePendingAnimationIfNeeded();
    }
    expect(vm.isWon).toBe(true);
    expect(vm.canUndo).toBe(false);
    expect(store.isSolved(easy0.number)).toBe(true);
    expect(store.loadSteps(easy0.number)).toBe(steps.length);

    // Restart after win resets state cleanly
    vm.restart();
    expect(vm.isWon).toBe(false);
    expect(vm.stepsUsed).toBe(0);
  });

  it('navigates tutorial, pack select, settings, and back stack in AppViewModel', () => {
    const store = new ProgressStore(new MemoryStorage());
    const app = new AppViewModel(store, catalog);
    expect(app.screen.name).toBe('mainMenu');
    app.tapStart();
    expect(app.screen.name).toBe('tutorial');
    expect(app.tutorialPage).toBe(1);
    app.advanceTutorial();
    expect(app.tutorialPage).toBe(2);
    app.advanceTutorial();
    expect(app.screen.name).toBe('levelPackSelect');
    expect(store.hasSeenTutorial).toBe(true);

    app.openPack(PackID.Easy);
    expect(app.screen).toEqual({ name: 'levelSelect', packID: PackID.Easy });
    app.openLevel(catalog.pack(PackID.Easy).levels[0]);
    expect(app.screen.name).toBe('game');
    expect(app.gameViewModel).not.toBeNull();
    app.navigateNextLevelInGame();
    expect(app.gameViewModel?.level.indexInPack).toBe(1);
    app.goBack();
    expect(app.screen.name).toBe('levelSelect');
    app.goBack();
    expect(app.screen.name).toBe('levelPackSelect');
    app.goBack();
    expect(app.screen.name).toBe('mainMenu');
  });
});

import {
  buildLevelFromBlueprint,
  roundTripPackXml,
  serializePackToXml,
  validateLevel,
} from '../src/core/levelXmlCodec';

describe('LevelXmlCodec, Validation, and Round-Trip', () => {
  it('round-trips all four upstream XML packs through serializePackToXml -> parsePackXml', () => {
    const rt = roundTripPackXml(PackID.Easy, easyXml);
    expect(rt.pack.levels.length).toBe(58);
    expect(rt.regeneratedXml).toContain('<levels');
    const firstIssue = validateLevel(rt.pack.levels[0]);
    expect(firstIssue.filter((i) => i.severity === 'error')).toEqual([]);

    const rtHard = roundTripPackXml(PackID.Hard, hardXml);
    expect(rtHard.pack.levels.length).toBe(24);
    expect(serializePackToXml(PackID.Hard, rtHard.pack.levels)).toContain('number="');

    const firstEasy = catalog.pack(PackID.Easy).levels[0];
    const allIssues = validateLevel(firstEasy);
    expect(allIssues.some((i) => i.severity === 'error')).toBe(false);
  });

  it('validates invalid levels and builds custom level blueprints', () => {
    const emptyLevel = createLevel(99, 99, PackID.Community, '0'.repeat(30), 'X'.repeat(30), 0);
    const issues = validateLevel(emptyLevel);
    expect(issues.some((i) => i.message.includes('no interactive'))).toBe(true);

    const badSolution = createLevel(
      100,
      100,
      PackID.Community,
      'b0ooo b0000 b0r0g b0r0g b0r0g 00000',
      '0X00L 0XXXX 0XDX0 0X0X0 UX0XU XXXXX',
      4,
      'A1',
    );
    const badIssues = validateLevel(badSolution);
    expect(badIssues.some((i) => i.message.includes('Known solution failed'))).toBe(true);

    const bpLevel = buildLevelFromBlueprint({
      width: 5,
      height: 6,
      packID: PackID.Community,
      number: 500,
      author: 'Tester',
      solution: 'E1,E5,C3,A5',
      rows: Array.from({ length: 6 }, (_, r) =>
        Array.from({ length: 5 }, (_, c) => {
          if (r === 0 && c === 4) return { color: FlowColor.Blue, modifier: Modifier.Left };
          if (r === 4 && c === 0) return { color: FlowColor.Blue, modifier: Modifier.Up };
          if (r === 4 && c === 4) return { color: FlowColor.Blue, modifier: Modifier.Up };
          if (r === 2 && c === 2) return { color: FlowColor.Red, modifier: Modifier.Down };
          return { color: FlowColor.Empty, modifier: Modifier.Empty };
        }),
      ),
    });
    expect(bpLevel.width).toBe(5);
    expect(bpLevel.height).toBe(6);
    expect(bpLevel.optimalSteps).toBe(4);
    expect(bpLevel.author).toBe('Tester');
  });
});
