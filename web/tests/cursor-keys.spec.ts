import { test, expect, type Page } from '@playwright/test';

// Compare the actual map pixels, independent of the CRT overlay, title fade
// and screenshot timing. Wait for the input handler's scheduled redraw.
async function mapPixels(page: Page) {
  return page.locator('#game-canvas').evaluate(async (canvas: HTMLCanvasElement) => {
    await new Promise(resolve => requestAnimationFrame(resolve));
    return canvas.toDataURL();
  });
}

test.describe('Cursor key navigation', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/');
    await expect(page.locator('#start-button')).toBeVisible();
    await page.keyboard.press('Enter');
    await expect(page.locator('#game-canvas')).toBeVisible();
    await expect(page.locator('#unit-info')).toHaveText('Commander');
  });

  test('a rectangular scrolling route returns to the original map and cursor', async ({ page }) => {
    const start = await mapPixels(page);
    let previous = start;
    for (const key of ['ArrowRight', 'ArrowDown', 'ArrowLeft', 'ArrowUp']) {
      for (let i = 0; i < 3; i++) await page.keyboard.press(key);
      const current = await mapPixels(page);
      expect(current === previous).toBe(false);
      previous = current;
    }
    expect(previous === start).toBe(true);
    await expect(page.locator('#unit-info')).toHaveText('Commander');
  });

  for (const [direction, back, limit] of [
    ['ArrowRight', 'ArrowLeft', 40],
    ['ArrowDown', 'ArrowUp', 21],
  ] as const) {
    test(`${direction} scrolls by one column or row`, async ({ page }) => {
      const start = await mapPixels(page);
      await page.keyboard.press(direction);
      expect(await mapPixels(page) === start).toBe(false);
    });

    test(`${back} scrolls back one column or row`, async ({ page }) => {
      const start = await mapPixels(page);
      await page.keyboard.press(direction);
      const next = await mapPixels(page);
      await page.keyboard.press(direction);
      expect(await mapPixels(page) === next).toBe(false);
      await page.keyboard.press(back);
      expect(await mapPixels(page) === next).toBe(true);
      await page.keyboard.press(back);
      expect(await mapPixels(page) === start).toBe(true);
    });

    test(`${back} stops at the near edge`, async ({ page }) => {
      const start = await mapPixels(page);
      await page.keyboard.press(back);
      expect(await mapPixels(page) === start).toBe(true);
    });

    test(`${direction} reaches the far edge and stops there`, async ({ page }) => {
      for (let i = 1; i < limit; i++) await page.keyboard.press(direction);
      const before = await mapPixels(page);
      await page.keyboard.press(direction);
      const edge = await mapPixels(page);
      expect(edge === before).toBe(false);
      await page.keyboard.press(direction);
      expect(await mapPixels(page) === edge).toBe(true);
      await page.keyboard.press(back);
      expect(await mapPixels(page) === before).toBe(true);
    });
  }
});
