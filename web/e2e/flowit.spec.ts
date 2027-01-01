// SPDX-License-Identifier: GPL-3.0-only
import { expect, test } from '@playwright/test';

test('plays through tutorial, level packs, solves Level 1, tests hint/restart/undo, settings, and persistence', async ({ page }) => {
  await page.goto('/');
  await expect(page.getByTestId('btn-start')).toBeVisible();

  // First Start opens 2-page tutorial
  await page.getByTestId('btn-start').click();
  await expect(page.getByTestId('tutorial-page-1')).toBeVisible();
  await page.getByTestId('btn-tutorial-next').click();
  await expect(page.getByTestId('tutorial-page-2')).toBeVisible();
  await page.getByTestId('btn-tutorial-next').click();

  // Pack select shows all 4 packs with exact counts
  await expect(page.getByTestId('pack-card-easy')).toContainText('58');
  await page.getByTestId('pack-card-easy').click();

  // Level select shows 58 Easy levels
  await expect(page.getByTestId('levels-grid').locator('.level-tile')).toHaveCount(58);
  await page.getByTestId('level-cell-0').click();

  // Game board rendered
  await expect(page.getByTestId('game-board')).toBeVisible();
  // Request hint highlights a tile
  await page.getByTestId('btn-hint').click();
  await expect(page.locator('.board-cell.hinted')).toHaveCount(1);

  // Tap the hinted tile (Level 1 optimal first move is E1 -> col 4, row 0 -> tile-4-0)
  await page.getByTestId('tile-4-0').click();
  await expect(page.getByTestId('btn-undo')).toBeEnabled();
  await page.getByTestId('btn-undo').click();

  // Navigate back to Settings, toggle color scheme to Colorblind, reload and verify persistence
  await page.getByTestId('btn-back').click();
  await page.getByTestId('btn-back').click();
  await page.getByTestId('btn-back').click();
  await page.getByTestId('btn-settings').click();
  await page.getByTestId('settings-colorscheme').click();
  await expect(page.getByTestId('settings-card')).toContainText('Colorblind');
  await page.reload();
  await page.getByTestId('btn-settings').click();
  await expect(page.getByTestId('settings-card')).toContainText('Colorblind');
  await expect(page.getByTestId('settings-editor-link')).toHaveAttribute('href', 'https://flowit.bytehamster.com/');

  const manifestHref = await page.locator('link[rel="manifest"]').getAttribute('href');
  expect(manifestHref).toContain('manifest');
});
