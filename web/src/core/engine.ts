// SPDX-License-Identifier: GPL-3.0-only
// engine.ts - FlowitEngine and deterministic FlowitHintEngine ported from FlowitCore/Engine/*.swift

import { FillPlan, GridCoord, planMove } from './filler';
import {
  FlowColor,
  Level,
  colorEquivalent,
  isInteractive,
} from './models';

export interface SolutionStep {
  notation: string;
  coord: GridCoord;
}

export interface SolutionReplayResult {
  totalSteps: number;
  executedSteps: number;
  solved: boolean;
  invalidStep: SolutionStep | null;
}

export interface MoveExecuted {
  executed: true;
  plan: FillPlan;
  won: boolean;
}

export interface MoveIgnored {
  executed: false;
}

export type MoveResult = MoveExecuted | MoveIgnored;

export function applyMove(level: Level, col: number, row: number): MoveResult {
  const plan = planMove(level, col, row);
  if (!plan) return { executed: false };
  if (plan.rotatedTo !== null) {
    level.map[col][row].modifier = plan.rotatedTo;
  }
  for (const wave of plan.waves) {
    for (const step of wave.steps) {
      level.map[step.coord.col][step.coord.row].modifier = step.newModifier;
    }
  }
  return { executed: true, plan, won: isWon(level) };
}

export function isWon(level: Level): boolean {
  for (let row = 0; row < level.height; row++) {
    for (let col = 0; col < level.width; col++) {
      const f = level.fieldAt(col, row);
      const expected = colorEquivalent(f.modifier);
      if (expected !== null && f.color !== expected) return false;
    }
  }
  return true;
}

export function mismatchedCellCount(level: Level): number {
  let count = 0;
  for (let row = 0; row < level.height; row++) {
    for (let col = 0; col < level.width; col++) {
      const f = level.fieldAt(col, row);
      const expected = colorEquivalent(f.modifier);
      if (expected !== null && f.color !== expected) count++;
    }
  }
  return count;
}

export function interactiveCoords(level: Level): GridCoord[] {
  const coords: GridCoord[] = [];
  for (let col = 0; col < level.width; col++) {
    for (let row = 0; row < level.height; row++) {
      if (isInteractive(level.fieldAt(col, row).modifier)) {
        coords.push({ col, row });
      }
    }
  }
  return coords;
}

/** Parses upstream solution strings like `"B4,E2,A5,C3"` (column A-E/F, 1-indexed row). */
export function parseSolution(solution: string): SolutionStep[] {
  const trimmed = solution.trim();
  if (!trimmed) return [];
  const steps: SolutionStep[] = [];
  for (const raw of trimmed.split(',')) {
    const token = raw.trim().toUpperCase();
    if (token.length < 2) continue;
    const colVal = token.charCodeAt(0) - 65;
    const rowNumber = Number.parseInt(token.slice(1), 10);
    if (!Number.isFinite(rowNumber) || rowNumber < 1 || colVal < 0) continue;
    steps.push({ notation: token, coord: { col: colVal, row: rowNumber - 1 } });
  }
  return steps;
}

export function playSolution(level: Level, solutionString: string): SolutionReplayResult {
  level.reset();
  const steps = parseSolution(solutionString);
  let executed = 0;
  for (const step of steps) {
    const res = applyMove(level, step.coord.col, step.coord.row);
    if (!res.executed) {
      return {
        totalSteps: steps.length,
        executedSteps: executed,
        solved: false,
        invalidStep: step,
      };
    }
    executed++;
  }
  return {
    totalSteps: steps.length,
    executedSteps: executed,
    solved: isWon(level),
    invalidStep: null,
  };
}

function boardsEqual(a: Level, b: Level): boolean {
  if (a.width !== b.width || a.height !== b.height) return false;
  for (let c = 0; c < a.width; c++) {
    for (let r = 0; r < a.height; r++) {
      const fa = a.fieldAt(c, r);
      const fb = b.fieldAt(c, r);
      if (fa.color !== fb.color || fa.modifier !== fb.modifier) return false;
    }
  }
  return true;
}

function boardSignature(level: Level): string {
  const parts: string[] = [];
  for (let c = 0; c < level.width; c++) {
    for (let r = 0; r < level.height; r++) {
      const f = level.fieldAt(c, r);
      parts.push(`${f.color}:${f.modifier}`);
    }
  }
  return parts.join('|');
}

/** Deterministic hint engine: known optimal solution prefix first, then bounded beam search. */
export function nextHint(level: Level, maxDepth = 5): GridCoord | null {
  if (isWon(level)) return null;

  if (level.solution) {
    const steps = parseSolution(level.solution);
    if (steps.length > 0) {
      const clone = new Level({
        indexInPack: level.indexInPack,
        number: level.number,
        packID: level.packID,
        optimalSteps: level.optimalSteps,
        solution: level.solution,
        author: level.author,
        width: level.width,
        height: level.height,
        buildMap: () => level.originalMap.map((col) => col.map((f) => ({ ...f }))),
      });
      for (let idx = 0; idx < steps.length; idx++) {
        if (boardsEqual(clone, level)) {
          return steps[idx].coord;
        }
        const res = applyMove(clone, steps[idx].coord.col, steps[idx].coord.row);
        if (!res.executed) break;
        if (idx === steps.length - 1) break;
      }
    }
  }

  return searchHint(level, maxDepth) ?? interactiveCoords(level)[0] ?? null;
}

function searchHint(level: Level, maxDepth: number): GridCoord | null {
  const interactive = interactiveCoords(level);
  if (interactive.length === 0) return null;

  interface Node {
    snapshot: ReturnType<Level['snapshot']>;
    firstMove: GridCoord;
    mismatches: number;
    depth: number;
  }

  const seen = new Set<string>();
  const frontier: Node[] = [];
  for (const coord of interactive) {
    const clone = level.clone();
    const res = applyMove(clone, coord.col, coord.row);
    if (!res.executed) continue;
    if (res.won) return coord;
    const sig = boardSignature(clone);
    if (seen.add(sig)) {
      frontier.push({
        snapshot: clone.snapshot(),
        firstMove: coord,
        mismatches: mismatchedCellCount(clone),
        depth: 1,
      });
    }
  }

  let bestNode = frontier.slice().sort((a, b) => a.mismatches - b.mismatches)[0] ?? null;
  let depth = 1;
  while (depth < maxDepth && frontier.length > 0) {
    frontier.sort((a, b) => a.mismatches - b.mismatches);
    const slice = frontier.slice(0, 12);
    const next: Node[] = [];
    for (const node of slice) {
      for (const coord of interactive) {
        const probe = level.clone();
        probe.restore(node.snapshot);
        const res = applyMove(probe, coord.col, coord.row);
        if (!res.executed) continue;
        if (res.won) return node.firstMove;
        const mismatch = mismatchedCellCount(probe);
        const sig = boardSignature(probe);
        if (seen.add(sig)) {
          const child: Node = {
            snapshot: probe.snapshot(),
            firstMove: node.firstMove,
            mismatches: mismatch,
            depth: node.depth + 1,
          };
          if (!bestNode || mismatch < bestNode.mismatches) bestNode = child;
          next.push(child);
        }
      }
    }
    frontier.length = 0;
    frontier.push(...next);
    depth++;
  }
  return bestNode?.firstMove ?? interactive[0];
}

export function encodeColor(c: FlowColor): string {
  switch (c) {
    case FlowColor.Dark:
      return 'd';
    case FlowColor.Green:
      return 'g';
    case FlowColor.Blue:
      return 'b';
    case FlowColor.Orange:
      return 'o';
    case FlowColor.Red:
      return 'r';
    case FlowColor.Empty:
      return '0';
  }
}
