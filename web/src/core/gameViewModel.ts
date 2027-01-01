// SPDX-License-Identifier: GPL-3.0-only
// gameViewModel.ts - GameViewModel & AppViewModel navigation/animation ported from FlowitCore/ViewModels/*.swift

import { FillPlan, GridCoord } from './filler';
import { applyMove, isWon, nextHint, parseSolution } from './engine';
import { Level, LevelCatalog, PackID } from './models';
import { ProgressStore } from './progressStore';

export type AppScreen =
  | { name: 'mainMenu' }
  | { name: 'tutorial' }
  | { name: 'levelPackSelect' }
  | { name: 'levelSelect'; packID: PackID }
  | { name: 'game'; levelNumber: number }
  | { name: 'settings' }
  | { name: 'about' };

export interface ActiveWaveCell {
  coord: GridCoord;
  newModifier: Level['map'][number][number]['modifier'];
  delaySeconds: number;
}

export interface SoundCallbacks {
  playClick?: () => void;
  playFill?: () => void;
  playWon?: () => void;
  hapticImpact?: () => void;
  hapticNotification?: () => void;
}

export class GameViewModel {
  level: Level;
  stepsUsed = 0;
  bestSteps: number;
  isFilling = false;
  isWon = false;
  isLocked = false;
  isNewBest = false;
  activeWaves: ActiveWaveCell[] = [];
  lastTouchedCoord: GridCoord | null = null;
  highlightedHintCoord: GridCoord | null = null;
  wiggleTrigger = 0;
  boardRevision = 0;

  private readonly store: ProgressStore;
  private readonly catalog: LevelCatalog;
  private readonly sound: SoundCallbacks;
  private undoTimers: number[] = [];
  private appliedWaveCount = 0;
  private pendingPlan: FillPlan | null = null;
  private undoStack: { snapshot: ReturnType<Level['snapshot']>; steps: number }[] = [];

  constructor(
    level: Level,
    store: ProgressStore,
    catalog: LevelCatalog,
    sound: SoundCallbacks = {},
  ) {
    this.level = level;
    this.store = store;
    this.catalog = catalog;
    this.sound = sound;
    this.bestSteps = ProgressStore.stepsNotSolved;
    this.isLocked = !store.isPlayable(level, catalog);
    this.loadLevel(level);
  }

  get canUndo(): boolean {
    return this.undoStack.length > 0 && !this.isFilling && !this.isWon;
  }

  get hasNextLevel(): boolean {
    const pack = this.catalog.pack(this.level.packID);
    return this.level.indexInPack + 1 < pack.levels.length;
  }

  get hasPreviousLevel(): boolean {
    return this.level.indexInPack > 0;
  }

  cancelAnimation(): void {
    for (const id of this.undoTimers) clearTimeout(id);
    this.undoTimers = [];
    this.pendingPlan = null;
    this.appliedWaveCount = 0;
    this.isFilling = false;
    this.activeWaves = [];
  }

  loadLevel(level: Level): void {
    this.cancelAnimation();
    this.level = level;
    this.level.reset();
    this.stepsUsed = 0;
    this.bestSteps = this.store.loadSteps(level.number);
    this.isWon = false;
    this.isFilling = false;
    this.isNewBest = false;
    this.isLocked = !this.store.isPlayable(level, this.catalog);
    this.undoStack = [];
    this.activeWaves = [];
    this.lastTouchedCoord = null;
    this.highlightedHintCoord = null;
    this.boardRevision++;
  }

  tapCell(col: number, row: number): boolean {
    if (this.isFilling || this.isWon || this.isLocked) return false;
    const plan = importPlanFor(this.level, col, row);
    if (!plan) return false;

    const preSnap = this.level.snapshot();
    this.undoStack.push({ snapshot: preSnap, steps: this.stepsUsed });
    this.stepsUsed++;
    this.lastTouchedCoord = { col, row };
    this.highlightedHintCoord = null;
    this.sound.playClick?.();
    this.sound.hapticImpact?.();

    if (plan.rotatedTo !== null) {
      this.level.map[col][row].modifier = plan.rotatedTo;
    }

    this.playWaves(plan);
    return true;
  }

  private playWaves(plan: FillPlan): void {
    this.cancelAnimation();
    this.isFilling = true;
    this.pendingPlan = plan;
    this.appliedWaveCount = 0;

    let elapsedMs = 0;
    for (let i = 0; i < plan.waves.length; i++) {
      const wave = plan.waves[i];
      const delaySec = elapsedMs / 1000;
      if (elapsedMs === 0) {
        this.applyWave(wave, 0);
        this.appliedWaveCount = i + 1;
      } else {
        const waveIdx = i;
        const id = window.setTimeout(() => {
          if (!this.isFilling || waveIdx < this.appliedWaveCount) return;
          this.applyWave(wave, delaySec);
          this.appliedWaveCount = waveIdx + 1;
        }, elapsedMs);
        this.undoTimers.push(id);
      }
      elapsedMs += wave.delayMilliseconds;
    }

    const finishDelay = Math.max(40, elapsedMs);
    const finishId = window.setTimeout(() => {
      if (!this.isFilling) return;
      this.undoTimers = [];
      this.pendingPlan = null;
      this.appliedWaveCount = plan.waves.length;
      this.activeWaves = [];
      this.finalizeMove();
    }, finishDelay);
    this.undoTimers.push(finishId);
  }

  private applyWave(wave: FillPlan['waves'][number], delaySeconds: number): void {
    if (wave.playsFillSound && wave.steps.length > 0) {
      this.sound.playFill?.();
    }
    const cells: ActiveWaveCell[] = [];
    for (const step of wave.steps) {
      this.level.map[step.coord.col][step.coord.row].modifier = step.newModifier;
      cells.push({
        coord: step.coord,
        newModifier: step.newModifier,
        delaySeconds,
      });
    }
    this.activeWaves = cells;
    this.boardRevision++;
  }

  /** Synchronously completes any in-flight animation (for tests and fast UI). */
  completePendingAnimationIfNeeded(): void {
    if (!this.isFilling) return;
    const plan = this.pendingPlan;
    const startIdx = this.appliedWaveCount;
    this.cancelAnimation();
    if (plan) {
      for (let i = startIdx; i < plan.waves.length; i++) {
        const wave = plan.waves[i];
        if (wave.playsFillSound && wave.steps.length > 0) this.sound.playFill?.();
        for (const step of wave.steps) {
          this.level.map[step.coord.col][step.coord.row].modifier = step.newModifier;
        }
      }
      this.finalizeMove();
    }
  }

  private finalizeMove(): void {
    this.isFilling = false;
    this.boardRevision++;
    if (isWon(this.level)) {
      this.isWon = true;
      const prevBest = this.store.loadSteps(this.level.number);
      const wasSolved = this.store.isSolved(this.level.number);
      this.store.makePlayed(this.level.number);
      this.store.saveSteps(this.level.number, this.stepsUsed);
      this.bestSteps = this.store.loadSteps(this.level.number);
      this.isNewBest =
        wasSolved && this.stepsUsed < prevBest && prevBest < ProgressStore.stepsNotSolved;
      this.sound.playWon?.();
      this.sound.hapticNotification?.();
    } else {
      this.isWon = false;
      this.isNewBest = false;
    }
  }

  restart(): void {
    this.cancelAnimation();
    this.isNewBest = false;
    if (this.stepsUsed !== 0) this.wiggleTrigger++;
    this.sound.playClick?.();
    this.level.reset();
    this.stepsUsed = 0;
    this.isWon = false;
    this.undoStack = [];
    this.activeWaves = [];
    this.lastTouchedCoord = null;
    this.highlightedHintCoord = null;
    this.boardRevision++;
  }

  undo(): void {
    if (!this.canUndo) return;
    const prev = this.undoStack.pop();
    if (!prev) return;
    this.cancelAnimation();
    this.sound.playClick?.();
    this.level.restore(prev.snapshot);
    this.stepsUsed = prev.steps;
    this.isWon = false;
    this.isNewBest = false;
    this.activeWaves = [];
    this.lastTouchedCoord = null;
    this.highlightedHintCoord = null;
    this.boardRevision++;
  }

  requestHint(): GridCoord | null {
    if (this.isFilling || this.isWon || this.isLocked) return null;
    this.sound.playClick?.();
    const hint = nextHint(this.level);
    this.highlightedHintCoord = hint;
    return hint;
  }

  /** Deterministic auto-solver helper executing the stored known solution step by step. */
  nextKnownSolutionStep(): GridCoord | null {
    if (!this.level.solution) return null;
    const steps = parseSolution(this.level.solution);
    if (this.stepsUsed >= 0 && this.stepsUsed < steps.length) {
      return steps[this.stepsUsed].coord;
    }
    return null;
  }
}

import { planMove } from './filler';
function importPlanFor(level: Level, col: number, row: number): FillPlan | null {
  return planMove(level, col, row);
}

export class AppViewModel {
  screen: AppScreen = { name: 'mainMenu' };
  selectedPack: PackID = PackID.Easy;
  tutorialPage = 1;
  gameViewModel: GameViewModel | null = null;

  readonly store: ProgressStore;
  readonly catalog: LevelCatalog;
  readonly sound: SoundCallbacks;

  constructor(store: ProgressStore, catalog: LevelCatalog, sound: SoundCallbacks = {}) {
    this.store = store;
    this.catalog = catalog;
    this.sound = sound;
  }

  tapStart(): void {
    this.sound.playClick?.();
    if (this.store.hasSeenTutorial || this.store.isSolved(0)) {
      this.screen = { name: 'levelPackSelect' };
    } else {
      this.tutorialPage = 1;
      this.screen = { name: 'tutorial' };
    }
  }

  openTutorial(): void {
    this.sound.playClick?.();
    this.tutorialPage = 1;
    this.screen = { name: 'tutorial' };
  }

  advanceTutorial(): void {
    this.sound.playClick?.();
    if (this.tutorialPage === 1) {
      this.tutorialPage = 2;
    } else {
      this.store.setHasSeenTutorial(true);
      this.screen = { name: 'levelPackSelect' };
    }
  }

  skipTutorial(): void {
    this.sound.playClick?.();
    this.store.setHasSeenTutorial(true);
    this.screen = { name: 'levelPackSelect' };
  }

  openSettings(): void {
    this.sound.playClick?.();
    this.screen = { name: 'settings' };
  }

  openAbout(): void {
    this.sound.playClick?.();
    this.screen = { name: 'about' };
  }

  openPack(packID: PackID): void {
    this.sound.playClick?.();
    this.selectedPack = packID;
    this.screen = { name: 'levelSelect', packID };
  }

  openLevel(level: Level): void {
    this.sound.playClick?.();
    this.selectedPack = level.packID;
    this.gameViewModel?.cancelAnimation();
    this.gameViewModel = new GameViewModel(level, this.store, this.catalog, this.sound);
    this.screen = { name: 'game', levelNumber: level.number };
  }

  goBack(): void {
    this.sound.playClick?.();
    switch (this.screen.name) {
      case 'mainMenu':
        break;
      case 'tutorial':
      case 'levelPackSelect':
      case 'settings':
        this.screen = { name: 'mainMenu' };
        break;
      case 'levelSelect':
        this.screen = { name: 'levelPackSelect' };
        break;
      case 'game':
        this.gameViewModel?.cancelAnimation();
        this.screen = { name: 'levelSelect', packID: this.selectedPack };
        break;
      case 'about':
        this.screen = { name: 'settings' };
        break;
    }
  }

  navigateNextLevelInGame(): void {
    const vm = this.gameViewModel;
    if (!vm) return;
    const pack = this.catalog.pack(vm.level.packID);
    const nextIdx = vm.level.indexInPack + 1;
    if (nextIdx < pack.levels.length) {
      this.openLevel(pack.levels[nextIdx]);
    }
  }

  navigatePreviousLevelInGame(): void {
    const vm = this.gameViewModel;
    if (!vm) return;
    const pack = this.catalog.pack(vm.level.packID);
    const prevIdx = vm.level.indexInPack - 1;
    if (prevIdx >= 0) {
      this.openLevel(pack.levels[prevIdx]);
    }
  }

  toggleVolume(): void {
    this.store.setVolumeOn(!this.store.isVolumeOn);
  }

  toggleHaptics(): void {
    this.store.setHapticsOn(!this.store.isHapticsOn);
  }

  cycleColorScheme(): void {
    this.store.setColorSchemeIndex(this.store.colorSchemeIndex + 1);
  }

  resetAllProgress(): void {
    this.store.resetAllProgress();
  }
}

export { applyMove };
