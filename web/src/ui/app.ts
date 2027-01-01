// SPDX-License-Identifier: GPL-3.0-only
// app.ts - Complete Flowit PWA UI

import '../styles.css';
import {
  ALL_PACKS,
  Field,
  Level,
  LevelCatalog,
  Modifier,
  PackID,
  fetchCatalog,
  modifierLabel,
  packSubtitle,
  packTitle,
} from '../core/models';
import { AppScreen, AppViewModel } from '../core/gameViewModel';
import { ProgressStore } from '../core/progressStore';
import { FlowitColorScheme, fillColorFor, schemeAt } from '../core/theme';

function el<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  attrs: Record<string, string> = {},
  text?: string,
): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') node.className = v;
    else node.setAttribute(k, v);
  }
  if (text !== undefined) node.textContent = text;
  return node;
}

function symbolForModifier(mod: Modifier): string {
  switch (mod) {
    case Modifier.Flood:
      return '✹';
    case Modifier.Bomb:
      return '✸';
    case Modifier.Up:
    case Modifier.RotateUp:
      return '↑';
    case Modifier.Right:
    case Modifier.RotateRight:
      return '→';
    case Modifier.Down:
    case Modifier.RotateDown:
      return '↓';
    case Modifier.Left:
    case Modifier.RotateLeft:
      return '←';
    default:
      return '';
  }
}

function createAudioHooks(): { playClick: () => void; playFill: () => void; playWon: () => void } {
  let ctx: AudioContext | null = null;
  const cache = new Map<string, AudioBuffer>();
  const ensureCtx = (): AudioContext | null => {
    try {
      if (!ctx) {
        const Ctor =
          window.AudioContext ||
          (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
        if (!Ctor) return null;
        ctx = new Ctor();
      }
      return ctx;
    } catch {
      return null;
    }
  };
  const play = (name: string): void => {
    const c = ensureCtx();
    if (!c) return;
    if (c.state === 'suspended') void c.resume().catch(() => {});
    const cached = cache.get(name);
    if (cached) {
      const src = c.createBufferSource();
      src.buffer = cached;
      src.connect(c.destination);
      src.start(0);
      return;
    }
    void fetch(`./sounds/${name}.wav`)
      .then((r) => r.arrayBuffer())
      .then((buf) => c.decodeAudioData(buf))
      .then((decoded) => {
        cache.set(name, decoded);
        const src = c.createBufferSource();
        src.buffer = decoded;
        src.connect(c.destination);
        src.start(0);
      })
      .catch(() => {});
  };
  return {
    playClick: () => play('click'),
    playFill: () => play('fill'),
    playWon: () => play('won'),
  };
}

function applyScheme(scheme: FlowitColorScheme): void {
  const root = document.documentElement;
  const hex = (n: number): string => `#${n.toString(16).padStart(6, '0').toUpperCase()}`;
  root.style.setProperty('--bg', hex(scheme.backgroundHex));
  root.style.setProperty('--header', hex(scheme.headerHex));
  root.style.setProperty('--accent', hex(scheme.accentHex));
  root.style.setProperty('--green', hex(scheme.perfectTileHex));
}

let toastTimer: number | undefined;
function showToast(text: string): void {
  document.querySelector('.toast')?.remove();
  const t = el('div', { class: 'toast', role: 'status' }, text);
  document.body.appendChild(t);
  if (toastTimer !== undefined) window.clearTimeout(toastTimer);
  toastTimer = window.setTimeout(() => t.remove(), 2000);
}

function topBar(
  title: string,
  onBack: () => void,
  extraButtons: { label: string; testId: string; onTap: () => void }[] = [],
): HTMLElement {
  const bar = el('header', { class: 'top-bar' });
  const back = el('button', { class: 'btn top', 'data-testid': 'btn-back' }, '← Back');
  back.addEventListener('click', onBack);
  bar.append(back, el('h1', {}, title));
  const actions = el('div', { class: 'top-bar-actions' });
  for (const b of extraButtons) {
    const btn = el('button', { class: 'btn top', 'data-testid': b.testId }, b.label);
    btn.addEventListener('click', b.onTap);
    actions.appendChild(btn);
  }
  bar.appendChild(actions);
  return bar;
}

async function main(): Promise<void> {
  const mount = document.getElementById('app');
  if (!mount) return;
  mount.appendChild(el('div', { class: 'menu-card' }, 'Loading Flowit levels...'));

  const catalog: LevelCatalog = await fetchCatalog('./levels/');
  const store = new ProgressStore(window.localStorage);
  const sound = createAudioHooks();
  let soundEnabled = () => store.isVolumeOn;

  const audioWrapped = {
    playClick: () => {
      if (soundEnabled()) sound.playClick();
    },
    playFill: () => {
      if (soundEnabled()) sound.playFill();
    },
    playWon: () => {
      if (soundEnabled()) sound.playWon();
    },
  };

  const app = new AppViewModel(store, catalog, audioWrapped);

  const render = (): void => {
    applyScheme(schemeAt(store.colorSchemeIndex));
    mount.innerHTML = '';

    const screen = app.screen;
    if (screen.name === 'mainMenu') {
      renderMainMenu(mount, app, render);
    } else if (screen.name === 'tutorial') {
      renderTutorial(mount, app, render);
    } else if (screen.name === 'levelPackSelect') {
      renderPackSelect(mount, app, render);
    } else if (screen.name === 'levelSelect') {
      renderLevelSelect(mount, app, render, screen.packID);
    } else if (screen.name === 'game') {
      renderGame(mount, app, render);
    } else if (screen.name === 'settings') {
      renderSettings(mount, app, render);
    } else if (screen.name === 'about') {
      renderAbout(mount, app, render);
    }
  };

  soundEnabled = () => store.isVolumeOn;
  render();
}

function renderMainMenu(root: HTMLElement, app: AppViewModel, render: () => void): void {
  const card = el('section', { class: 'menu-card', 'data-testid': 'screen-main-menu' });
  card.appendChild(el('div', { class: 'menu-title' }, 'FLOWIT'));
  const stats = app.store.computePackStats(PackID.Easy, app.catalog);
  card.appendChild(
    el(
      'p',
      { class: 'menu-subtitle' },
      `Logic color-flooding puzzle • ${app.catalog.allLevels().length} levels • Easy solved ${stats.solvedLevels}/${stats.totalLevels}`,
    ),
  );
  const buttons = el('div', { class: 'menu-buttons' });
  const startBtn = el('button', { class: 'btn primary', 'data-testid': 'btn-start' }, 'Start');
  startBtn.addEventListener('click', () => {
    app.tapStart();
    render();
  });
  const settingsBtn = el('button', { class: 'btn', 'data-testid': 'btn-settings' }, 'Settings');
  settingsBtn.addEventListener('click', () => {
    app.openSettings();
    render();
  });
  const tutorialBtn = el('button', { class: 'btn', 'data-testid': 'btn-how-to-play' }, 'How to Play');
  tutorialBtn.addEventListener('click', () => {
    app.openTutorial();
    render();
  });
  buttons.append(startBtn, settingsBtn, tutorialBtn);
  card.appendChild(buttons);
  root.appendChild(card);
}

function renderTutorial(root: HTMLElement, app: AppViewModel, render: () => void): void {
  root.appendChild(topBar('HOW TO PLAY', () => { app.goBack(); render(); }));
  const card = el('section', { class: 'tutorial-card', 'data-testid': `tutorial-page-${app.tutorialPage}` });
  if (app.tutorialPage === 1) {
    card.appendChild(el('h2', {}, 'Fill the board with matching colors'));
    card.appendChild(
      el(
        'p',
        {},
        'Every colored tile has a target border color. Tap a special tile (flood, arrow, or bomb) to flood-fill empty cells with your fill color.',
      ),
    );
  } else {
    card.appendChild(el('h2', {}, 'Modifiers & shortcuts'));
    card.appendChild(
      el(
        'p',
        {},
        'Arrows fill in one direction, bombs clear a 3x3 blast, and rotating tiles turn clockwise before filling. You can undo, restart, or ask for a hint from the game bar.',
      ),
    );
  }
  const actions = el('div', { class: 'game-actions' });
  const skipBtn = el('button', { class: 'btn', 'data-testid': 'btn-skip-tutorial' }, 'Skip');
  skipBtn.addEventListener('click', () => {
    app.skipTutorial();
    render();
  });
  const nextBtn = el(
    'button',
    { class: 'btn primary', 'data-testid': 'btn-tutorial-next' },
    app.tutorialPage === 1 ? 'Next →' : 'Start Playing',
  );
  nextBtn.addEventListener('click', () => {
    app.advanceTutorial();
    render();
  });
  actions.append(skipBtn, nextBtn);
  card.appendChild(actions);
  root.appendChild(card);
}

function renderPackSelect(root: HTMLElement, app: AppViewModel, render: () => void): void {
  root.appendChild(topBar('SELECT PACK', () => { app.goBack(); render(); }));
  const grid = el('section', { class: 'packs-grid', 'data-testid': 'packs-grid' });
  for (const packID of ALL_PACKS) {
    const pack = app.catalog.pack(packID);
    const stats = app.store.computePackStats(packID, app.catalog);
    const firstLevel = pack.levels[0];
    const unlocked =
      packID === PackID.Easy ||
      stats.solvedLevels > 0 ||
      (firstLevel ? app.store.isPlayable(firstLevel, app.catalog) : false);

    const card = el('div', {
      class: `pack-card${unlocked ? '' : ' locked'}`,
      'data-testid': `pack-card-${packID}`,
    });
    card.appendChild(el('div', { class: 'pack-title' }, packTitle(packID)));
    card.appendChild(el('div', { class: 'pack-sub' }, packSubtitle(packID)));
    let unlockHint = '';
    if (!unlocked) {
      unlockHint =
        packID === PackID.Medium
          ? 'Solve Level 1 of Easy to unlock'
          : 'Solve Level 1 of Medium to unlock';
      card.appendChild(el('div', { class: 'pack-sub' }, unlockHint));
    }
    card.appendChild(
      el('div', { class: 'pack-sub' }, `${stats.solvedLevels}/${stats.totalLevels} solved · ${stats.perfectLevels} optimal`),
    );
    const track = el('div', { class: 'progress-track' });
    const fill = el('div', { class: 'progress-fill' });
    fill.style.width = `${Math.round(stats.completionFraction * 100)}%`;
    track.appendChild(fill);
    card.appendChild(track);

    card.addEventListener('click', () => {
      app.openPack(packID);
      render();
    });
    grid.appendChild(card);
  }
  root.appendChild(grid);
}

function renderLevelSelect(
  root: HTMLElement,
  app: AppViewModel,
  render: () => void,
  packID: PackID,
): void {
  const pack = app.catalog.pack(packID);
  const stats = app.store.computePackStats(packID, app.catalog);
  root.appendChild(topBar(`${packTitle(packID)} (${pack.levels.length})`, () => { app.goBack(); render(); }));
  root.appendChild(
    el(
      'div',
      { class: 'game-hud' },
      `${stats.solvedLevels}/${stats.totalLevels} Solved · ${stats.perfectLevels} Optimal`,
    ),
  );

  const grid = el('section', { class: 'levels-grid', 'data-testid': 'levels-grid' });
  for (const level of pack.levels) {
    const solved = app.store.isSolved(level.number);
    const perfect = app.store.isPerfect(level);
    const playable = app.store.isPlayable(level, app.catalog);
    const best = app.store.loadSteps(level.number);
    const cls = `level-tile${solved ? (perfect ? ' perfect' : ' completed') : ''}${!playable ? ' locked' : ''}`;
    const tile = el('button', {
      class: cls,
      'data-testid': `level-cell-${level.indexInPack}`,
    });
    if (!playable && !solved) {
      tile.append(el('span', {}, '🔒'), el('small', {}, `${level.indexInPack + 1}`));
    } else {
      tile.append(
        el('span', {}, String(level.indexInPack + 1)),
        el(
          'small',
          {},
          solved ? `${perfect ? '★' : '✓'} ${best}` : level.optimalSteps > 0 ? `Opt: ${level.optimalSteps}` : 'Free',
        ),
      );
    }
    tile.addEventListener('click', () => {
      app.openLevel(level);
      render();
    });
    grid.appendChild(tile);
  }
  root.appendChild(grid);
}

function renderGame(root: HTMLElement, app: AppViewModel, render: () => void): void {
  const vm = app.gameViewModel;
  if (!vm) {
    app.goBack();
    render();
    return;
  }
  const scheme = schemeAt(app.store.colorSchemeIndex);
  const level = vm.level;
  const pack = app.catalog.pack(level.packID);

  root.appendChild(
    topBar(
      `LEVEL ${level.indexInPack + 1} / ${pack.levels.length}`,
      () => {
        app.goBack();
        render();
      },
      [
        ...(vm.hasPreviousLevel
          ? [{ label: '‹ Prev', testId: 'btn-prev-level', onTap: () => { app.navigatePreviousLevelInGame(); render(); } }]
          : []),
        ...(vm.hasNextLevel
          ? [{ label: 'Next ›', testId: 'btn-next-level', onTap: () => { app.navigateNextLevelInGame(); render(); } }]
          : []),
      ],
    ),
  );

  root.appendChild(
    el(
      'div',
      { class: 'game-hud', 'data-testid': 'game-hud' },
      `Steps: ${vm.stepsUsed} · Best: ${vm.bestSteps === ProgressStore.stepsNotSolved ? '—' : vm.bestSteps} · Optimal: ${level.optimalSteps > 0 ? level.optimalSteps : '—'}`,
    ),
  );

  const wrap = el('div', { class: 'game-board-wrap' });
  const board = el('div', { class: 'game-board', 'data-testid': 'game-board' });
  board.style.gridTemplateColumns = `repeat(${level.width}, auto)`;

  const waveSet = new Set(vm.activeWaves.map((w) => `${w.coord.col},${w.coord.row}`));

  for (let row = 0; row < level.height; row++) {
    for (let col = 0; col < level.width; col++) {
      const field: Field = level.fieldAt(col, row);
      const isTransparent = field.modifier === Modifier.Transparent;
      const isHinted =
        vm.highlightedHintCoord?.col === col && vm.highlightedHintCoord?.row === row;
      const isWave = waveSet.has(`${col},${row}`);
      const cls = `board-cell${isTransparent ? ' transparent' : ''}${isHinted ? ' hinted' : ''}${isWave ? ' wave-flash' : ''}${!app.store.isPlayable(level, app.catalog) ? ' preview-locked' : ''}`;
      const cell = el('button', {
        class: cls,
        'data-testid': `tile-${col}-${row}`,
        title: modifierLabel(field.modifier) || field.color,
      });
      if (!isTransparent) {
        cell.style.background = fillColorFor(scheme, field.color);
        const sym = symbolForModifier(field.modifier);
        if (sym) cell.textContent = sym;
      } else {
        cell.disabled = true;
      }
      cell.addEventListener('click', () => {
        const moved = vm.tapCell(col, row);
        if (moved) {
          window.setTimeout(() => {
            vm.completePendingAnimationIfNeeded();
            render();
          }, 130);
        } else {
          render();
        }
      });
      board.appendChild(cell);
    }
  }
  wrap.appendChild(board);
  root.appendChild(wrap);

  const actions = el('div', { class: 'game-actions' });
  const undoBtn = el('button', { class: 'btn', 'data-testid': 'btn-undo' }, '↶ Undo');
  undoBtn.disabled = !vm.canUndo;
  undoBtn.addEventListener('click', () => {
    vm.undo();
    render();
  });
  const restartBtn = el('button', { class: 'btn', 'data-testid': 'btn-restart' }, '↻ Restart');
  restartBtn.addEventListener('click', () => {
    vm.restart();
    render();
  });
  const hintBtn = el('button', { class: 'btn', 'data-testid': 'btn-hint' }, '💡 Hint');
  hintBtn.addEventListener('click', () => {
    const h = vm.requestHint();
    if (h) showToast(`Hint: column ${String.fromCharCode(65 + h.col)}${h.row + 1}`);
    render();
  });
  actions.append(undoBtn, restartBtn, hintBtn);
  root.appendChild(actions);

  if (vm.isLocked) {
    const overlay = el('div', { class: 'win-overlay', 'data-testid': 'locked-overlay' });
    const card = el('div', { class: 'win-card' });
    card.appendChild(el('h2', {}, 'Level Locked'));
    card.appendChild(el('p', {}, 'Solve earlier levels to unlock this puzzle.'));
    const previewBtn = el('button', { class: 'btn primary', 'data-testid': 'btn-preview-board' }, 'Close Preview');
    previewBtn.addEventListener('click', () => {
      app.goBack();
      render();
    });
    card.appendChild(previewBtn);
    overlay.appendChild(card);
    root.appendChild(overlay);
  } else if (vm.isWon) {
    const overlay = el('div', { class: 'win-overlay', 'data-testid': 'win-overlay' });
    const card = el('div', { class: 'win-card' });
    card.appendChild(
      el(
        'h2',
        { 'data-testid': 'win-headline' },
        level.optimalSteps > 0 && vm.stepsUsed <= level.optimalSteps ? '★ Optimal Solution!' : 'Level Complete!',
      ),
    );
    card.appendChild(
      el(
        'p',
        {},
        `Solved in ${vm.stepsUsed} step${vm.stepsUsed === 1 ? '' : 's'} (optimal: ${level.optimalSteps > 0 ? level.optimalSteps : '—'})`,
      ),
    );
    const row = el('div', { class: 'game-actions' });
    const replayBtn = el('button', { class: 'btn', 'data-testid': 'btn-replay' }, 'Replay');
    replayBtn.addEventListener('click', () => {
      vm.restart();
      render();
    });
    row.appendChild(replayBtn);
    if (vm.hasNextLevel) {
      const nextBtn = el('button', { class: 'btn primary', 'data-testid': 'btn-next' }, 'Next Level →');
      nextBtn.addEventListener('click', () => {
        app.navigateNextLevelInGame();
        render();
      });
      row.appendChild(nextBtn);
    }
    card.appendChild(row);
    overlay.appendChild(card);
    root.appendChild(overlay);
  }
}

function renderSettings(root: HTMLElement, app: AppViewModel, render: () => void): void {
  root.appendChild(topBar('SETTINGS', () => { app.goBack(); render(); }));
  const card = el('section', { class: 'menu-card', 'data-testid': 'settings-card' });

  const addToggle = (label: string, testId: string, isOn: boolean, fn: () => void): void => {
    const row = el('label', { class: 'setting-row' });
    row.appendChild(el('span', {}, label));
    const input = el('input', { type: 'checkbox', 'data-testid': testId }) as HTMLInputElement;
    input.checked = isOn;
    input.addEventListener('change', () => {
      fn();
      render();
    });
    row.appendChild(input);
    card.appendChild(row);
  };

  addToggle('Sound Effects', 'settings-sound', app.store.isVolumeOn, () => app.toggleVolume());
  addToggle('Haptics', 'settings-haptics', app.store.isHapticsOn, () => app.toggleHaptics());

  const colorRow = el('div', { class: 'setting-row' });
  colorRow.appendChild(el('span', {}, `Color Scheme: ${schemeAt(app.store.colorSchemeIndex).name}`));
  const switchBtn = el('button', { class: 'btn', 'data-testid': 'settings-colorscheme' }, 'Switch');
  switchBtn.addEventListener('click', () => {
    app.cycleColorScheme();
    render();
  });
  colorRow.appendChild(switchBtn);
  card.appendChild(colorRow);

  const editorRow = el('div', { class: 'setting-row' });
  editorRow.appendChild(el('span', {}, 'Level Editor'));
  editorRow.appendChild(
    el(
      'a',
      {
        class: 'btn',
        href: 'https://flowit.bytehamster.com/',
        target: '_blank',
        rel: 'noopener',
        'data-testid': 'settings-editor-link',
      },
      'Open Web Editor',
    ),
  );
  card.appendChild(editorRow);

  const buttons = el('div', { class: 'menu-buttons' });
  const resetBtn = el('button', { class: 'btn danger', 'data-testid': 'settings-reset' }, 'Reset Progress');
  resetBtn.addEventListener('click', () => {
    app.resetAllProgress();
    showToast('Progress reset');
    render();
  });
  const aboutBtn = el('button', { class: 'btn', 'data-testid': 'settings-about' }, 'About & License');
  aboutBtn.addEventListener('click', () => {
    app.openAbout();
    render();
  });
  buttons.append(resetBtn, aboutBtn);
  card.appendChild(buttons);
  root.appendChild(card);
}

function renderAbout(root: HTMLElement, app: AppViewModel, render: () => void): void {
  root.appendChild(topBar('ABOUT & LICENSE', () => { app.goBack(); render(); }));
  const card = el('section', { class: 'tutorial-card' });
  card.appendChild(el('h2', {}, 'Flowit Web PWA v1.0.0'));
  card.appendChild(
    el(
      'p',
      {},
      'Native TypeScript Web PWA port of Flowit by ByteHamster and contributors. Licensed under GNU GPLv3.',
    ),
  );
  card.appendChild(
    el('p', {}, `Loaded ${app.catalog.allLevels().length} levels across all 4 packs (Easy, Medium, Hard, Community).`),
  );
  const links = el('div', { class: 'game-actions' });
  links.append(
    el('a', { class: 'btn', href: 'https://github.com/Flowit-Game/Flowit', target: '_blank', rel: 'noopener' }, 'Upstream GPLv3'),
    el('a', { class: 'btn', href: 'https://www.gnu.org/licenses/gpl-3.0.html', target: '_blank', rel: 'noopener' }, 'License Text'),
  );
  card.appendChild(links);
  root.appendChild(card);
}

void main();

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void navigator.serviceWorker.register('./sw.js').catch(() => {});
  });
}

export type { AppScreen, Level };
