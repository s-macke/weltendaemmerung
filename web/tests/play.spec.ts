import { test, expect, type Page } from '@playwright/test';

test.beforeEach(async ({ page }) => {
  await page.goto('/');
  await expect(page.locator('#start-button')).toBeVisible();
  await expect(page.locator('#game-canvas')).toBeHidden();
  await page.keyboard.press('Enter');
  await expect(page.locator('#game-canvas')).toBeVisible();
});

async function tileClicker(page: Page) {
  const box = await page.locator('#game-canvas').boundingBox();
  if (!box) throw new Error('No game canvas');
  return (x: number, y: number, button: 'left' | 'right' = 'left') =>
    page.mouse.click(box.x + (x + .5) * box.width / 40, box.y + (y + .5) * box.height / 19, { button });
}

test('multi-step movement, deselection, gates and the corner control', async ({ page }) => {
  const click = await tileClicker(page);
  const info = page.locator('#unit-info');
  const terrain = page.locator('#terrain-info');
  await click(19, 12);
  await expect(info).toHaveText('Commander');
  await click(21, 12, 'right');
  await expect(info).toBeEmpty();
  await click(19, 12);
  await click(21, 12);
  await expect(info).toHaveText('Commander');
  await expect(page.locator('#unit-stats')).toContainText('Mov:8/10');

  const phase = page.locator('.phase-indicator.active');
  const player = page.locator('#player-indicator');
  await click(0, 0);
  await expect(player).toHaveText('DAILOR');
  await expect(phase).toHaveText('MOV');
  await page.keyboard.press('Space');
  await expect(player).toHaveText('ELDOIN');
  await expect(phase).toHaveText('ATK');
  await page.locator('#end-turn-button').click();
  await page.locator('#end-turn-button').click();
  await expect(phase).toHaveText('FOR');
  await click(4, 5);
  await expect(terrain).toContainText('Pavement');
  await click(4, 5);
  await expect(terrain).toContainText('Gate');
});

test('round 15 is playable through Dailor fortification', async ({ page }) => {
  const end = page.locator('#end-turn-button');
  const player = page.locator('#player-indicator');
  const phase = page.locator('.phase-indicator.active');
  await end.evaluate((button: HTMLButtonElement) => {
    for (let i = 0; i < 84; i++) button.click();
  });
  await expect(page.locator('#turn-number')).toHaveText('15');
  await expect(player).toHaveText('ELDOIN');
  await expect(phase).toHaveText('MOV');
  for (let i = 0; i < 5; i++) await page.keyboard.press('Space');
  await expect(player).toHaveText('DAILOR');
  await expect(phase).toHaveText('FOR');
  await end.click();
  await expect(page.locator('#winner-name')).toHaveText('ELDOIN WINS!');
  await expect(page.locator('#victory-message')).toContainText('15 full rounds');

  await page.keyboard.press('Space');
  await expect(page.locator('#play-again-button')).toBeVisible();
  await page.keyboard.press('Enter');
  await page.locator('#start-button').click();
  await expect(page.locator('#game-canvas')).toBeVisible();
  await expect(page.locator('#turn-number')).toHaveText('1');
  await expect(player).toHaveText('ELDOIN');
  await expect(phase).toHaveText('MOV');
  await expect(page.locator('#unit-info')).toHaveText('Commander');
});

test('a fading title screen cannot restart a game that has already begun', async ({ page }) => {
  await page.keyboard.press('Enter');
  await page.keyboard.press('Space');
  await page.locator('#app').evaluate(el => Promise.all(el.getAnimations().map(anim => anim.finished)));
  await expect(page.locator('#title-screen')).toBeHidden();
  await expect(page.locator('#player-indicator')).toHaveText('DAILOR');
});

test('a stationary mouse entering the canvas leaves keyboard scrolling intact', async ({ page }) => {
  const canvas = page.locator('#game-canvas');
  const box = await canvas.boundingBox();
  if (!box) throw new Error('No game canvas');
  await page.clock.install();
  // When the title disappears under the pointer, mouseenter can arrive
  // without a mousemove. Run two ticks of the 100 ms edge-scroll timer.
  await canvas.dispatchEvent('mouseenter', {
    clientX: box.x + box.width / 2, clientY: box.y + box.height / 2,
  });
  await page.keyboard.press('ArrowRight');
  await page.clock.runFor(250);
  await expect(page.locator('#unit-info')).toBeEmpty();
  await page.keyboard.press('ArrowLeft');
  await expect(page.locator('#unit-info')).toHaveText('Commander');
});

test.describe('touch controls', () => {
  test.use({ hasTouch: true });

  test('taps select and move once, including after scrolling', async ({ page }) => {
    const canvas = page.locator('#game-canvas');
    const box = await canvas.boundingBox();
    if (!box) throw new Error('No game canvas');
    const tap = (col: number, row: number) => canvas.tap({ position: {
      x: (col + .5) * box.width / 40,
      y: (row + .5) * box.height / 19,
    } });
    await tap(19, 12);
    await page.keyboard.press('ArrowRight');
    await tap(20, 12);
    await expect(page.locator('#unit-info')).toHaveText('Commander');
    await expect(page.locator('#unit-stats')).toContainText('Mov:8/10');
    await page.keyboard.press('ArrowLeft');
    await tap(0, 0);
    await expect(page.locator('#player-indicator')).toHaveText('DAILOR');
    await expect(page.locator('.phase-indicator.active')).toHaveText('MOV');
  });
});

test('a Bloodsucker can win at the western edge without a kill', async ({ page }) => {
  const click = await tileClicker(page);
  const end = page.locator('#end-turn-button');
  const player = page.locator('#player-indicator');
  await end.click();
  // Row 1 is clear west of the Bloodsucker at (74,1). Fly 12 cells per round.
  let scroll = 0;
  const route = [[74, 40], [62, 40], [50, 20], [38, 20], [26, 0], [14, 0], [2, 0]] as const;
  for (const [x, left] of route) {
    while (scroll < left) {
      await page.keyboard.press('ArrowRight');
      scroll++;
    }
    while (scroll > left) {
      await page.keyboard.press('ArrowLeft');
      scroll--;
    }
    await expect(player).toHaveText('DAILOR');
    await click(x - left, 1);
    await expect(page.locator('#unit-info')).toContainText('Bloodsucker');
    await click(Math.max(0, x - 12) - left, 1);
    if (x > 12) {
      await expect(page.locator('#unit-stats')).toContainText('Mov:0/12');
      await end.evaluate((button: HTMLButtonElement) => {
        for (let i = 0; i < 6; i++) button.click();
      });
    }
  }
  await expect(page.locator('#winner-name')).toHaveText('DAILOR WINS!');
  await expect(page.locator('#victory-message')).toContainText('western edge');
});

test('hovered tile follows scrolling and a second click resolves combat', async ({ page }) => {
  const click = await tileClicker(page);
  const info = page.locator('#unit-info');
  const stats = page.locator('#unit-stats');
  const end = page.locator('#end-turn-button');

  await click(19, 12, 'right');
  await expect(info).toHaveText('Commander');
  await page.keyboard.press('ArrowRight');
  await expect(info).toBeEmpty();
  await page.keyboard.press('ArrowLeft');
  await expect(info).toHaveText('Commander');

  // Scroll to (34,12) and fly a Bloodsucker toward Eldoin in two rounds.
  for (let i = 0; i < 34; i++) await page.keyboard.press('ArrowRight');
  for (let i = 0; i < 12; i++) await page.keyboard.press('ArrowDown');
  await end.click();
  await click(36, 11); // (70,23)
  await expect(info).toHaveText('Bloodsucker');
  await click(24, 11); // (58,23)
  await expect(info).toHaveText('Bloodsucker');
  for (let i = 0; i < 6; i++) await page.keyboard.press('Space');
  await click(24, 11);
  await click(19, 9); // (53,21)
  await expect(info).toHaveText('Bloodsucker');
  await end.click();

  await click(11, 6); // Archer (45,18), range 8
  await expect(stats).toContainText('Act:1/1');
  await click(19, 9); // sqrt(8² + 3²) rounds down to 8. First bonus is 3.
  await expect(stats).toContainText('Def:2/10');
  await click(11, 6);
  await expect(stats).toContainText('Act:0/1');
  await click(18, 8); // Spear Bearers (52,20)
  await click(19, 9);
  await expect(info).toBeEmpty();
});
