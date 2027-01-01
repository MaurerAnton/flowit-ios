// SPDX-License-Identifier: GPL-3.0-only
// levelXmlCodec.ts - Bidirectional Flowit XML level pack serializer, validation, and level editor codec

import {
  Field,
  FlowColor,
  Level,
  Modifier,
  PackID,
  colorEquivalent,
  createLevel,
  isInteractive,
  parsePackXml,
} from './models';
import { playSolution } from './engine';

export interface RawLevelRecord {
  number: number;
  color: string;
  modifier: string;
  solution: string;
  author?: string;
}

export function encodeColorChar(c: FlowColor): string {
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

export function encodeModifierChar(m: Modifier): string {
  switch (m) {
    case Modifier.Dark:
      return 'd';
    case Modifier.Green:
      return 'g';
    case Modifier.Blue:
      return 'b';
    case Modifier.Orange:
      return 'o';
    case Modifier.Red:
      return 'r';
    case Modifier.Empty:
      return '0';
    case Modifier.Transparent:
      return 'X';
    case Modifier.Flood:
      return 'F';
    case Modifier.Bomb:
      return 'B';
    case Modifier.Up:
      return 'U';
    case Modifier.Right:
      return 'R';
    case Modifier.Left:
      return 'L';
    case Modifier.Down:
      return 'D';
    case Modifier.RotateUp:
      return 'w';
    case Modifier.RotateRight:
      return 'x';
    case Modifier.RotateLeft:
      return 'a';
    case Modifier.RotateDown:
      return 's';
  }
}

export function serializeLevelToXml(level: Level, indent = '    '): string {
  const colorRows: string[] = [];
  const modRows: string[] = [];
  for (let row = 0; row < level.height; row++) {
    let cLine = '';
    let mLine = '';
    for (let col = 0; col < level.width; col++) {
      const f = level.fieldAt(col, row);
      cLine += encodeColorChar(f.color);
      mLine += encodeModifierChar(f.modifier);
    }
    colorRows.push(cLine);
    modRows.push(mLine);
  }
  const attrs: string[] = [
    `number="${level.number}"`,
    `solution="${level.solution}"`,
  ];
  if (level.author) attrs.push(`author="${level.author.replace(/"/g, '&quot;')}"`);
  const colorJoined = colorRows.join(`\n${indent}           `);
  const modJoined = modRows.join(`\n${indent}           `);
  return [
    `${indent}<level`,
    `${indent}    ${attrs.join('\n' + indent + '    ')}`,
    `${indent}    color="${colorJoined}"`,
    `${indent}    modifier="\n${indent}           ${modJoined}" />`,
  ].join('\n');
}

export function serializePackToXml(packID: PackID, levels: Level[]): string {
  const body = levels.map((l) => serializeLevelToXml(l, '    ')).join('\n\n');
  return `<?xml version="1.0" encoding="utf-8" ?>\n<levels pack="${packID}" count="${levels.length}">\n${body}\n</levels>\n`;
}

export interface LevelIssue {
  levelNumber: number;
  field?: string;
  message: string;
  severity: 'error' | 'warning';
}

/** Validates a level's board integrity, interactive presence, and known solution replayability. */
export function validateLevel(level: Level): LevelIssue[] {
  const issues: LevelIssue[] = [];
  const interactive = [];
  let matchingCount = 0;
  let coloredCount = 0;

  for (let col = 0; col < level.width; col++) {
    for (let row = 0; row < level.height; row++) {
      const f = level.fieldAt(col, row);
      if (f.modifier === Modifier.Transparent) {
        if (f.color !== FlowColor.Empty) {
          issues.push({
            levelNumber: level.number,
            field: `${col},${row}`,
            message: 'Transparent wall cell has non-empty color',
            severity: 'warning',
          });
        }
        continue;
      }
      coloredCount++;
      if (isInteractive(f.modifier)) interactive.push({ col, row });
      const expected = colorEquivalent(f.modifier);
      if (expected !== null && expected === f.color) matchingCount++;
    }
  }

  if (interactive.length === 0) {
    issues.push({
      levelNumber: level.number,
      message: 'Level contains no interactive filler tiles',
      severity: 'error',
    });
  }

  if (level.solution) {
    const clone = level.clone();
    const replay = playSolution(clone, level.solution);
    level.reset();
    if (!replay.solved) {
      issues.push({
        levelNumber: level.number,
        message: `Known solution failed to solve level (executed ${replay.executedSteps}/${replay.totalSteps})`,
        severity: 'error',
      });
    }
    if (level.optimalSteps > 0 && level.optimalSteps !== replay.executedSteps) {
      issues.push({
        levelNumber: level.number,
        message: 'Optimal step count does not match solution length',
        severity: 'warning',
      });
    }
  } else {
    issues.push({
      levelNumber: level.number,
      message: 'No reference solution attached',
      severity: 'warning',
    });
  }

  if (coloredCount === 0) {
    issues.push({
      levelNumber: level.number,
      message: 'Board is completely empty',
      severity: 'error',
    });
  }
  if (matchingCount === level.width * level.height) {
    issues.push({
      levelNumber: level.number,
      message: 'Start state is already solved',
      severity: 'warning',
    });
  }

  return issues;
}

export interface CustomLevelBlueprint {
  width: 5 | 6;
  height: 6 | 8;
  packID: PackID;
  number: number;
  author?: string;
  rows: { color: FlowColor; modifier: Modifier }[][];
  solution?: string;
}

export function buildLevelFromBlueprint(bp: CustomLevelBlueprint): Level {
  const colorChars: string[] = [];
  const modChars: string[] = [];
  for (let row = 0; row < bp.height; row++) {
    for (let col = 0; col < bp.width; col++) {
      const cell = bp.rows[row]?.[col] ?? {
        color: FlowColor.Empty,
        modifier: Modifier.Transparent,
      };
      colorChars.push(encodeColorChar(cell.color));
      modChars.push(encodeModifierChar(cell.modifier));
    }
  }
  const sol = (bp.solution ?? '').trim();
  const optimal = sol ? sol.split(',').filter(Boolean).length : 0;
  return createLevel(
    bp.number,
    bp.number,
    bp.packID,
    colorChars.join(''),
    modChars.join(''),
    optimal,
    sol,
    bp.author,
  );
}

export function roundTripPackXml(packID: PackID, xmlString: string): {
  pack: ReturnType<typeof parsePackXml>;
  regeneratedXml: string;
} {
  const pack = parsePackXml(packID, xmlString);
  const regeneratedXml = serializePackToXml(packID, pack.levels);
  return { pack, regeneratedXml };
}

export function summarizeFieldLegend(field: Field): string {
  return `${field.color}/${field.modifier}`;
}
