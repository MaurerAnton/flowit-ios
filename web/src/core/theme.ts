// SPDX-License-Identifier: GPL-3.0-only
// theme.ts - Exact palette sampled from upstream textures ported from FlowitCore/Theme/FlowitTheme.swift

import { FlowColor } from './models';

export interface FlowitColorScheme {
  index: number;
  name: string;
  isColorblind: boolean;
  backgroundHex: number;
  headerHex: number;
  accentHex: number;
  darkHex: number;
  greenHex: number;
  blueHex: number;
  orangeHex: number;
  redHex: number;
  emptyFillHex: number;
  borderStrokeHex: number;
  lockedTileHex: number;
  completedTileHex: number;
  perfectTileHex: number;
}

function toHex(n: number): string {
  return `#${n.toString(16).padStart(6, '0').toUpperCase()}`;
}

export const COLOR_SCHEMES: FlowitColorScheme[] = [
  {
    index: 0,
    name: 'Classic',
    isColorblind: false,
    backgroundHex: 0xeeeeee,
    headerHex: 0x488dd4,
    accentHex: 0x488dd4,
    darkHex: 0x7d6a6c,
    greenHex: 0x689f38,
    blueHex: 0x68a6e5,
    orangeHex: 0xf6ca18,
    redHex: 0xf51518,
    emptyFillHex: 0xffffff,
    borderStrokeHex: 0xffffff,
    lockedTileHex: 0xbdbdbd,
    completedTileHex: 0x5c9be0,
    perfectTileHex: 0x689f38,
  },
  {
    index: 1,
    name: 'Colorblind',
    isColorblind: true,
    backgroundHex: 0xeeeeee,
    headerHex: 0x006ead,
    accentHex: 0x005585,
    darkHex: 0x9b9b9b,
    greenHex: 0x005585,
    blueHex: 0x59bbf2,
    orangeHex: 0xf6ca18,
    redHex: 0xbf4b00,
    emptyFillHex: 0xffffff,
    borderStrokeHex: 0xffffff,
    lockedTileHex: 0xbdbdbd,
    completedTileHex: 0x59bbf2,
    perfectTileHex: 0x005585,
  },
];

export function schemeAt(index: number): FlowitColorScheme {
  return COLOR_SCHEMES[index] ?? COLOR_SCHEMES[0];
}

export function cssColor(hex: number): string {
  return toHex(hex);
}

export function fillColorFor(scheme: FlowitColorScheme, color: FlowColor): string {
  switch (color) {
    case FlowColor.Dark:
      return cssColor(scheme.darkHex);
    case FlowColor.Green:
      return cssColor(scheme.greenHex);
    case FlowColor.Blue:
      return cssColor(scheme.blueHex);
    case FlowColor.Orange:
      return cssColor(scheme.orangeHex);
    case FlowColor.Red:
      return cssColor(scheme.redHex);
    case FlowColor.Empty:
      return cssColor(scheme.emptyFillHex);
  }
}
