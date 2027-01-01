// SPDX-License-Identifier: GPL-3.0-only
// progressStore.ts - ProgressStore persistence & unlock rules ported from FlowitCore/Persistence/ProgressStore.swift

import { Level, LevelCatalog, PackID } from './models';

export interface KeyValueStorage {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}

export interface PlayedProgress {
  solvedNumbers: number[];
  bestSteps: Record<string, number>;
  scrollOffsets: Record<string, number>;
}

export interface AppPreferences {
  volumeOn: boolean;
  hapticsOn: boolean;
  colorSchemeIndex: number;
  hasSeenTutorial: boolean;
}

export interface SavedEnvelope {
  progress: PlayedProgress;
  preferences: AppPreferences;
}

export interface PackStats {
  packID: PackID;
  totalLevels: number;
  solvedLevels: number;
  perfectLevels: number;
  fiveBySixCount: number;
  sixByEightCount: number;
  completionFraction: number;
}

export class ProgressStore {
  static readonly stepsNotSolved = 999;
  static readonly unlockNextLevels = 5;
  static readonly numberOfColorSchemes = 2;

  progress: PlayedProgress;
  preferences: AppPreferences;
  private readonly storage: KeyValueStorage | null;
  private readonly key: string;

  constructor(
    storage: KeyValueStorage | null = null,
    key = 'flowit_progress.json',
    initialProgress?: PlayedProgress,
    initialPreferences?: AppPreferences,
  ) {
    this.storage = storage;
    this.key = key;
    this.progress = initialProgress ?? { solvedNumbers: [], bestSteps: {}, scrollOffsets: {} };
    this.preferences = initialPreferences ?? {
      volumeOn: true,
      hapticsOn: true,
      colorSchemeIndex: 0,
      hasSeenTutorial: false,
    };
    if (storage) {
      const raw = storage.getItem(key);
      if (raw) {
        try {
          const env = JSON.parse(raw) as SavedEnvelope;
          if (env && env.progress && env.preferences) {
            this.progress = {
              solvedNumbers: Array.isArray(env.progress.solvedNumbers)
                ? env.progress.solvedNumbers
                : [],
              bestSteps: env.progress.bestSteps ?? {},
              scrollOffsets: env.progress.scrollOffsets ?? {},
            };
            this.preferences = { ...this.preferences, ...env.preferences };
          }
        } catch {
          // Corrupt storage safely falls back to defaults
        }
      }
    }
  }

  private persist(): void {
    if (!this.storage) return;
    const env: SavedEnvelope = { progress: this.progress, preferences: this.preferences };
    this.storage.setItem(this.key, JSON.stringify(env));
  }

  makePlayed(levelNumber: number): void {
    if (!this.progress.solvedNumbers.includes(levelNumber)) {
      this.progress.solvedNumbers.push(levelNumber);
    }
    this.persist();
  }

  makeUnPlayed(levelNumber: number): void {
    this.progress.solvedNumbers = this.progress.solvedNumbers.filter((n) => n !== levelNumber);
    this.persist();
  }

  isSolved(levelNumber: number): boolean {
    return this.progress.solvedNumbers.includes(levelNumber);
  }

  loadSteps(levelNumber: number): number {
    return this.progress.bestSteps[String(levelNumber)] ?? ProgressStore.stepsNotSolved;
  }

  saveSteps(levelNumber: number, steps: number): void {
    const current = this.loadSteps(levelNumber);
    if (current > steps) {
      this.progress.bestSteps[String(levelNumber)] = steps;
      this.persist();
    }
  }

  get isVolumeOn(): boolean {
    return this.preferences.volumeOn;
  }

  setVolumeOn(v: boolean): void {
    this.preferences.volumeOn = v;
    this.persist();
  }

  get isHapticsOn(): boolean {
    return this.preferences.hapticsOn;
  }

  setHapticsOn(v: boolean): void {
    this.preferences.hapticsOn = v;
    this.persist();
  }

  get colorSchemeIndex(): number {
    return this.preferences.colorSchemeIndex;
  }

  setColorSchemeIndex(idx: number): void {
    this.preferences.colorSchemeIndex =
      ((idx % ProgressStore.numberOfColorSchemes) + ProgressStore.numberOfColorSchemes) %
      ProgressStore.numberOfColorSchemes;
    this.persist();
  }

  get hasSeenTutorial(): boolean {
    return this.preferences.hasSeenTutorial;
  }

  setHasSeenTutorial(v: boolean): void {
    this.preferences.hasSeenTutorial = v;
    this.persist();
  }

  scrollOffset(packID: PackID): number | null {
    const val = this.progress.scrollOffsets[packID];
    return val === undefined ? null : val;
  }

  saveScrollOffset(offset: number, packID: PackID): void {
    this.progress.scrollOffsets[packID] = offset;
    this.persist();
  }

  solvedCount(pack: { levels: Level[] }): number {
    return pack.levels.filter((l) => this.isSolved(l.number)).length;
  }

  perfectCount(pack: { levels: Level[] }): number {
    return pack.levels.filter((l) => this.isPerfect(l)).length;
  }

  isPerfect(level: Level): boolean {
    return level.optimalSteps > 0 && this.loadSteps(level.number) <= level.optimalSteps;
  }

  isPlayable(level: Level, catalog: LevelCatalog): boolean {
    let cursor: Level | null = level;
    for (let step = 0; step <= ProgressStore.unlockNextLevels; step++) {
      if (!cursor) return false;
      if (cursor.indexInPack === 0) {
        if (cursor.packID === PackID.Easy) return true;
        const firstEasy = catalog.pack(PackID.Easy).levels[0];
        const firstMedium = catalog.pack(PackID.Medium).levels[0];
        if (!firstEasy || !firstMedium) return false;
        if (cursor.packID === PackID.Medium) return this.isSolved(firstEasy.number);
        return this.isSolved(firstMedium.number);
      }
      if (this.isSolved(cursor.number)) return true;
      const pack = catalog.pack(cursor.packID);
      const prevIndex: number = cursor.indexInPack - 1;
      cursor = prevIndex >= 0 && prevIndex < pack.levels.length ? pack.levels[prevIndex] : null;
    }
    return false;
  }

  resetAllProgress(): void {
    this.progress = { solvedNumbers: [], bestSteps: {}, scrollOffsets: {} };
    this.persist();
  }

  computePackStats(packID: PackID, catalog: LevelCatalog): PackStats {
    const pack = catalog.pack(packID);
    let fiveBySix = 0;
    let sixByEight = 0;
    for (const level of pack.levels) {
      if (level.width === 6 && level.height === 8) sixByEight++;
      else fiveBySix++;
    }
    const solvedLevels = this.solvedCount(pack);
    return {
      packID,
      totalLevels: pack.levels.length,
      solvedLevels,
      perfectLevels: this.perfectCount(pack),
      fiveBySixCount: fiveBySix,
      sixByEightCount: sixByEight,
      completionFraction: pack.levels.length > 0 ? solvedLevels / pack.levels.length : 0,
    };
  }
}
