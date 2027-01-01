// SPDX-License-Identifier: GPL-3.0-only
// models.ts - FlowColor, Modifier, Field, Level, LevelPack, XML LevelCatalog ported from FlowitCore/Models/*.swift

export enum FlowColor {
  Dark = 'dark',
  Green = 'green',
  Blue = 'blue',
  Orange = 'orange',
  Red = 'red',
  Empty = 'empty',
}

export function flowColorFromChar(ch: string): FlowColor {
  switch (ch) {
    case 'r':
      return FlowColor.Red;
    case 'g':
      return FlowColor.Green;
    case 'b':
      return FlowColor.Blue;
    case 'o':
      return FlowColor.Orange;
    case 'd':
      return FlowColor.Dark;
    default:
      return FlowColor.Empty;
  }
}

export enum Modifier {
  Dark = 'dark',
  Green = 'green',
  Blue = 'blue',
  Orange = 'orange',
  Red = 'red',
  Empty = 'empty',
  Transparent = 'transparent',
  Flood = 'flood',
  Bomb = 'bomb',
  Up = 'up',
  Right = 'right',
  Left = 'left',
  Down = 'down',
  RotateUp = 'rotateUp',
  RotateRight = 'rotateRight',
  RotateLeft = 'rotateLeft',
  RotateDown = 'rotateDown',
}

export function modifierFromChar(ch: string): Modifier {
  switch (ch) {
    case 'r':
      return Modifier.Red;
    case 'g':
      return Modifier.Green;
    case 'b':
      return Modifier.Blue;
    case 'o':
      return Modifier.Orange;
    case 'd':
      return Modifier.Dark;
    case 'F':
      return Modifier.Flood;
    case 'U':
      return Modifier.Up;
    case 'R':
      return Modifier.Right;
    case 'L':
      return Modifier.Left;
    case 'D':
      return Modifier.Down;
    case 'w':
      return Modifier.RotateUp;
    case 'x':
      return Modifier.RotateRight;
    case 'a':
      return Modifier.RotateLeft;
    case 's':
      return Modifier.RotateDown;
    case 'B':
      return Modifier.Bomb;
    case '0':
      return Modifier.Empty;
    default:
      return Modifier.Transparent;
  }
}

export function modifierFromColor(c: FlowColor): Modifier {
  switch (c) {
    case FlowColor.Dark:
      return Modifier.Dark;
    case FlowColor.Green:
      return Modifier.Green;
    case FlowColor.Blue:
      return Modifier.Blue;
    case FlowColor.Orange:
      return Modifier.Orange;
    case FlowColor.Red:
      return Modifier.Red;
    case FlowColor.Empty:
      return Modifier.Empty;
  }
}

export function colorEquivalent(mod: Modifier): FlowColor | null {
  switch (mod) {
    case Modifier.Dark:
      return FlowColor.Dark;
    case Modifier.Green:
      return FlowColor.Green;
    case Modifier.Blue:
      return FlowColor.Blue;
    case Modifier.Orange:
      return FlowColor.Orange;
    case Modifier.Red:
      return FlowColor.Red;
    case Modifier.Empty:
      return FlowColor.Empty;
    default:
      return null;
  }
}

export function isRotating(mod: Modifier): boolean {
  return (
    mod === Modifier.RotateDown ||
    mod === Modifier.RotateUp ||
    mod === Modifier.RotateLeft ||
    mod === Modifier.RotateRight
  );
}

export function rotateModifier(mod: Modifier): Modifier {
  switch (mod) {
    case Modifier.RotateUp:
      return Modifier.RotateRight;
    case Modifier.RotateRight:
      return Modifier.RotateDown;
    case Modifier.RotateDown:
      return Modifier.RotateLeft;
    case Modifier.RotateLeft:
      return Modifier.RotateUp;
    default:
      return Modifier.Transparent;
  }
}

export function isInteractive(mod: Modifier): boolean {
  return (
    mod === Modifier.Flood ||
    mod === Modifier.Bomb ||
    mod === Modifier.Up ||
    mod === Modifier.Right ||
    mod === Modifier.Left ||
    mod === Modifier.Down ||
    mod === Modifier.RotateUp ||
    mod === Modifier.RotateRight ||
    mod === Modifier.RotateLeft ||
    mod === Modifier.RotateDown
  );
}

export function modifierLabel(mod: Modifier): string {
  switch (mod) {
    case Modifier.Flood:
      return 'Flood';
    case Modifier.Bomb:
      return 'Bomb';
    case Modifier.Up:
    case Modifier.RotateUp:
      return 'Up';
    case Modifier.Right:
    case Modifier.RotateRight:
      return 'Right';
    case Modifier.Left:
    case Modifier.RotateLeft:
      return 'Left';
    case Modifier.Down:
    case Modifier.RotateDown:
      return 'Down';
    default:
      return '';
  }
}

export interface Field {
  color: FlowColor;
  modifier: Modifier;
  isVisited: boolean;
}

export function cloneField(f: Field): Field {
  return { color: f.color, modifier: f.modifier, isVisited: f.isVisited };
}

export enum PackID {
  Easy = 'easy',
  Medium = 'medium',
  Hard = 'hard',
  Community = 'community',
}

export const ALL_PACKS: PackID[] = [
  PackID.Easy,
  PackID.Medium,
  PackID.Hard,
  PackID.Community,
];

export function packXmlFileName(packID: PackID): string {
  switch (packID) {
    case PackID.Easy:
      return 'levelsEasy.xml';
    case PackID.Medium:
      return 'levelsMedium.xml';
    case PackID.Hard:
      return 'levelsHard.xml';
    case PackID.Community:
      return 'levelsCommunity.xml';
  }
}

export function packTitle(packID: PackID): string {
  switch (packID) {
    case PackID.Easy:
      return 'EASY';
    case PackID.Medium:
      return 'MEDIUM';
    case PackID.Hard:
      return 'HARD';
    case PackID.Community:
      return 'COMMUNITY';
  }
}

export function packSubtitle(packID: PackID): string {
  switch (packID) {
    case PackID.Easy:
      return 'Friendly puzzles — no takeaway tricks needed';
    case PackID.Medium:
      return 'Clever chains and mixed modifiers';
    case PackID.Hard:
      return 'Deep multi-step brain teasers';
    case PackID.Community:
      return 'Contributed levels from the Flowit community';
  }
}

export interface LevelDefinition {
  indexInPack: number;
  number: number;
  packID: PackID;
  optimalSteps: number;
  solution: string;
  author?: string;
  width: number;
  height: number;
  buildMap: () => Field[][];
}

export interface BoardSnapshot {
  width: number;
  height: number;
  map: Field[][];
}

export class Level {
  readonly indexInPack: number;
  readonly number: number;
  readonly packID: PackID;
  readonly optimalSteps: number;
  readonly solution: string;
  readonly author?: string;
  readonly width: number;
  readonly height: number;
  readonly originalMap: Field[][];
  map: Field[][];

  constructor(def: LevelDefinition) {
    this.indexInPack = def.indexInPack;
    this.number = def.number;
    this.packID = def.packID;
    this.optimalSteps = def.optimalSteps;
    this.solution = def.solution;
    this.author = def.author;
    this.width = def.width;
    this.height = def.height;
    this.originalMap = def.buildMap();
    this.map = this.originalMap.map((col) => col.map(cloneField));
  }

  reset(): void {
    this.map = this.originalMap.map((col) => col.map(cloneField));
  }

  fieldAt(x: number, y: number): Field {
    return this.map[x][y];
  }

  setField(field: Field, x: number, y: number): void {
    this.map[x][y] = field;
  }

  unvisitAll(): void {
    for (let c = 0; c < this.width; c++) {
      for (let r = 0; r < this.height; r++) {
        this.map[c][r].isVisited = false;
      }
    }
  }

  snapshot(): BoardSnapshot {
    return {
      width: this.width,
      height: this.height,
      map: this.map.map((col) => col.map(cloneField)),
    };
  }

  restore(snap: BoardSnapshot): void {
    if (snap.width !== this.width || snap.height !== this.height || snap.map.length !== this.width) {
      return;
    }
    this.map = snap.map.map((col) => col.map(cloneField));
  }

  clone(): Level {
    const cloned = new Level({
      indexInPack: this.indexInPack,
      number: this.number,
      packID: this.packID,
      optimalSteps: this.optimalSteps,
      solution: this.solution,
      author: this.author,
      width: this.width,
      height: this.height,
      buildMap: () => this.originalMap.map((col) => col.map(cloneField)),
    });
    cloned.map = this.map.map((col) => col.map(cloneField));
    return cloned;
  }
}

export interface LevelPack {
  id: PackID;
  levels: Level[];
}

export interface LevelCatalog {
  packs: Record<PackID, LevelPack>;
  allLevels: () => Level[];
  pack: (id: PackID) => LevelPack;
}

export function createLevel(
  indexInPack: number,
  number: number,
  packID: PackID,
  colorsRaw: string,
  modifiersRaw: string,
  optimalSteps: number,
  solution = '',
  author?: string,
): Level {
  const compactColor = colorsRaw.replace(/\s+/g, '');
  const compactModifier = modifiersRaw.replace(/\s+/g, '');
  const is6x8 = compactColor.length === 6 * 8 && compactModifier.length === 6 * 8;
  const w = is6x8 ? 6 : 5;
  const h = is6x8 ? 8 : 6;
  return new Level({
    indexInPack,
    number,
    packID,
    optimalSteps,
    solution,
    author,
    width: w,
    height: h,
    buildMap: () => {
      const grid: Field[][] = [];
      for (let col = 0; col < w; col++) {
        const column: Field[] = [];
        for (let row = 0; row < h; row++) {
          const idx = col + row * w;
          if (idx < compactColor.length && idx < compactModifier.length) {
            column.push({
              color: flowColorFromChar(compactColor[idx]),
              modifier: modifierFromChar(compactModifier[idx]),
              isVisited: false,
            });
          } else {
            column.push({
              color: FlowColor.Empty,
              modifier: Modifier.Transparent,
              isVisited: false,
            });
          }
        }
        grid.push(column);
      }
      return grid;
    },
  });
}

/** Parses Flowit level pack XML using exact DOM/regex attribute parsing matching LevelPack.java. */
export function parsePackXml(packID: PackID, xmlString: string): LevelPack {
  const levels: Level[] = [];
  const levelRe = /<level\b([^>]*?)\/?>/g;
  let match: RegExpExecArray | null;
  const attr = (src: string, name: string): string | undefined => {
    const m = new RegExp(`${name}\\s*=\\s*"([^"]*)"`).exec(src);
    return m ? m[1] : undefined;
  };

  while ((match = levelRe.exec(xmlString)) !== null) {
    const attrs = match[1];
    const numStr = attr(attrs, 'number');
    const color = attr(attrs, 'color');
    const modifier = attr(attrs, 'modifier');
    if (!numStr || !color || !modifier) continue;
    const number = Number.parseInt(numStr.trim(), 10);
    if (!Number.isFinite(number)) continue;
    const solution = (attr(attrs, 'solution') ?? '').trim();
    const authorRaw = attr(attrs, 'author')?.trim();
    const author = authorRaw ? authorRaw : undefined;
    const optimalSteps = solution
      ? solution.split(',').map((s) => s.trim()).filter(Boolean).length
      : 0;
    levels.push(
      createLevel(levels.length, number, packID, color, modifier, optimalSteps, solution, author),
    );
  }

  if (levels.length === 0) {
    throw new Error(`Level pack contains no levels: ${packXmlFileName(packID)}`);
  }
  return { id: packID, levels };
}

export function buildCatalog(
  easyXml: string,
  mediumXml: string,
  hardXml: string,
  communityXml: string,
): LevelCatalog {
  const packs: Record<PackID, LevelPack> = {
    [PackID.Easy]: parsePackXml(PackID.Easy, easyXml),
    [PackID.Medium]: parsePackXml(PackID.Medium, mediumXml),
    [PackID.Hard]: parsePackXml(PackID.Hard, hardXml),
    [PackID.Community]: parsePackXml(PackID.Community, communityXml),
  };
  return {
    packs,
    allLevels: () => ALL_PACKS.flatMap((p) => packs[p].levels),
    pack: (id: PackID) => packs[id],
  };
}

export async function fetchCatalog(baseUrl = './levels/'): Promise<LevelCatalog> {
  const read = async (p: PackID): Promise<string> => {
    const res = await fetch(`${baseUrl}${packXmlFileName(p)}`);
    if (!res.ok) throw new Error(`Failed to load ${packXmlFileName(p)}`);
    return res.text();
  };
  const [e, m, h, c] = await Promise.all([
    read(PackID.Easy),
    read(PackID.Medium),
    read(PackID.Hard),
    read(PackID.Community),
  ]);
  return buildCatalog(e, m, h, c);
}
