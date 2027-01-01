// SPDX-License-Identifier: GPL-3.0-only
// filler.ts - Exact FloodFiller, DirectionFiller, BombFiller, and FillerPlanner ported from FlowitCore/Engine/Filler.swift

import {
  Field,
  FlowColor,
  Level,
  Modifier,
  cloneField,
  isRotating,
  modifierFromColor,
  rotateModifier,
} from './models';

export interface GridCoord {
  col: number;
  row: number;
}

export type FillKind =
  | { kind: 'flood' }
  | { kind: 'bomb' }
  | { kind: 'direction'; dx: number; dy: number };

export const FLOOD_DELAY_MS = 60;
export const BOMB_DELAY_MS = 100;
export const DIRECTION_DELAY_MS = 40;

export function fillKindDelay(kind: FillKind): number {
  if (kind.kind === 'flood') return FLOOD_DELAY_MS;
  if (kind.kind === 'bomb') return BOMB_DELAY_MS;
  return DIRECTION_DELAY_MS;
}

export interface FillStep {
  coord: GridCoord;
  newModifier: Modifier;
}

export interface FillWave {
  delayMilliseconds: number;
  steps: FillStep[];
  playsFillSound: boolean;
}

export interface FillPlan {
  origin: GridCoord;
  kind: FillKind;
  originColor: FlowColor;
  rotatedFrom: Modifier | null;
  rotatedTo: Modifier | null;
  waves: FillWave[];
  totalDurationMilliseconds: number;
}

export function fillKindFor(mod: Modifier): FillKind | null {
  switch (mod) {
    case Modifier.Flood:
      return { kind: 'flood' };
    case Modifier.Bomb:
      return { kind: 'bomb' };
    case Modifier.Up:
    case Modifier.RotateUp:
      return { kind: 'direction', dx: 0, dy: -1 };
    case Modifier.Right:
    case Modifier.RotateRight:
      return { kind: 'direction', dx: 1, dy: 0 };
    case Modifier.Left:
    case Modifier.RotateLeft:
      return { kind: 'direction', dx: -1, dy: 0 };
    case Modifier.Down:
    case Modifier.RotateDown:
      return { kind: 'direction', dx: 0, dy: 1 };
    default:
      return null;
  }
}

function cloneMap(map: Field[][]): Field[][] {
  return map.map((col) => col.map(cloneField));
}

export function planMove(level: Level, col: number, row: number): FillPlan | null {
  if (col < 0 || col >= level.width || row < 0 || row >= level.height) return null;
  const originField = level.fieldAt(col, row);
  const kind = fillKindFor(originField.modifier);
  if (!kind) return null;

  const working = cloneMap(level.map);
  const originModifier = originField.modifier;
  const originColor = originField.color;
  let rotatedFrom: Modifier | null = null;
  let rotatedTo: Modifier | null = null;
  if (isRotating(originModifier)) {
    rotatedFrom = originModifier;
    rotatedTo = rotateModifier(originModifier);
    working[col][row].modifier = rotatedTo;
  }

  const targetModifier = modifierFromColor(originColor);
  let waves: FillWave[];
  if (kind.kind === 'flood') {
    waves = planFlood(working, level.width, level.height, col, row, targetModifier);
  } else if (kind.kind === 'bomb') {
    waves = planBomb(working, level.width, level.height, col, row, targetModifier);
  } else {
    waves = planDirection(
      working,
      level.width,
      level.height,
      col,
      row,
      kind.dx,
      kind.dy,
      targetModifier,
    );
  }

  const totalDurationMilliseconds = waves.reduce((acc, w) => acc + w.delayMilliseconds, 0);
  return {
    origin: { col, row },
    kind,
    originColor,
    rotatedFrom,
    rotatedTo,
    waves,
    totalDurationMilliseconds,
  };
}

function planFlood(
  working: Field[][],
  width: number,
  height: number,
  originCol: number,
  originRow: number,
  targetModifier: Modifier,
): FillWave[] {
  const runBfsPass = (from: Modifier, to: Modifier): { waves: FillWave[]; filled: boolean } => {
    const waves: FillWave[] = [];
    let somethingFilled = false;
    const visited = Array.from({ length: width }, () => new Array<boolean>(height).fill(false));
    const queue: { col: number; row: number; dist: number }[] = [
      { col: originCol, row: originRow, dist: 0 },
    ];
    let head = 0;
    visited[originCol][originRow] = true;
    let lastDist = 1;

    while (head < queue.length) {
      const node = queue[head++];
      const neighbors: [number, number, number][] = [
        [node.col - 1, node.row, node.dist + 1],
        [node.col + 1, node.row, node.dist + 1],
        [node.col, node.row - 1, node.dist + 1],
        [node.col, node.row + 1, node.dist + 1],
      ];
      for (const [nc, nr, dist] of neighbors) {
        if (nc < 0 || nc >= width || nr < 0 || nr >= height || visited[nc][nr]) continue;
        visited[nc][nr] = true;
        if (working[nc][nr].modifier === from) {
          if (lastDist !== dist) {
            lastDist = dist;
            waves.push({ delayMilliseconds: FLOOD_DELAY_MS, steps: [], playsFillSound: true });
          }
          working[nc][nr].modifier = to;
          const step: FillStep = { coord: { col: nc, row: nr }, newModifier: to };
          if (waves.length === 0) {
            waves.push({ delayMilliseconds: FLOOD_DELAY_MS, steps: [step], playsFillSound: true });
          } else {
            const existing = waves[waves.length - 1];
            existing.steps.push(step);
          }
          somethingFilled = true;
          queue.push({ col: nc, row: nr, dist });
        }
      }
    }
    return { waves, filled: somethingFilled };
  };

  // Pass 1: EMPTY -> targetModifier; Pass 2 fallback: targetModifier -> EMPTY
  const pass1 = runBfsPass(Modifier.Empty, targetModifier);
  if (pass1.filled) return pass1.waves;
  return runBfsPass(targetModifier, Modifier.Empty).waves;
}

function planDirection(
  working: Field[][],
  width: number,
  height: number,
  originCol: number,
  originRow: number,
  dx: number,
  dy: number,
  targetModifier: Modifier,
): FillWave[] {
  const runPass = (from: Modifier, to: Modifier): { waves: FillWave[]; filled: boolean } => {
    let x = originCol + dx;
    let y = originRow + dy;
    const waves: FillWave[] = [];
    let filled = false;
    while (x >= 0 && x < width && y >= 0 && y < height && working[x][y].modifier === from) {
      working[x][y].modifier = to;
      filled = true;
      waves.push({
        delayMilliseconds: DIRECTION_DELAY_MS,
        steps: [{ coord: { col: x, row: y }, newModifier: to }],
        playsFillSound: true,
      });
      x += dx;
      y += dy;
    }
    return { waves, filled };
  };

  const fwd = runPass(Modifier.Empty, targetModifier);
  if (fwd.filled) return fwd.waves;
  return runPass(targetModifier, Modifier.Empty).waves;
}

function planBomb(
  working: Field[][],
  width: number,
  height: number,
  originCol: number,
  originRow: number,
  targetModifier: Modifier,
): FillWave[] {
  const makeStep = (col: number, row: number): FillStep | null => {
    if (col < 0 || col >= width || row < 0 || row >= height) return null;
    if (working[col][row].modifier !== Modifier.Transparent) {
      working[col][row].modifier = targetModifier;
      return { coord: { col, row }, newModifier: targetModifier };
    }
    return null;
  };

  const waves: FillWave[] = [];
  const center = makeStep(originCol, originRow);
  waves.push({
    delayMilliseconds: BOMB_DELAY_MS,
    steps: center ? [center] : [],
    playsFillSound: true,
  });

  const orthoCoords: [number, number][] = [
    [originCol + 1, originRow],
    [originCol, originRow + 1],
    [originCol - 1, originRow],
    [originCol, originRow - 1],
  ];
  const orthoSteps = orthoCoords
    .map(([c, r]) => makeStep(c, r))
    .filter((s): s is FillStep => s !== null);
  waves.push({
    delayMilliseconds: BOMB_DELAY_MS,
    steps: orthoSteps,
    playsFillSound: orthoSteps.length > 0,
  });

  const diagCoords: [number, number][] = [
    [originCol + 1, originRow - 1],
    [originCol + 1, originRow + 1],
    [originCol - 1, originRow - 1],
    [originCol - 1, originRow + 1],
  ];
  const diagSteps = diagCoords
    .map(([c, r]) => makeStep(c, r))
    .filter((s): s is FillStep => s !== null);
  waves.push({
    delayMilliseconds: BOMB_DELAY_MS,
    steps: diagSteps,
    playsFillSound: diagSteps.length > 0,
  });
  return waves;
}
