const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');

const GAME_URL = process.env.GAME_URL || 'http://127.0.0.1:3025';
const OUT_DIR = process.env.QA_OUTPUT || '/tmp/kaliyuga-3d-qa';

async function main() {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  const browser = await chromium.launch({
    executablePath: process.env.CHROME_PATH || undefined,
    headless: true,
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'],
  });

  const errors = [];
  const shots = [];

  try {
    const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
    page.on('pageerror', (e) => errors.push(String(e)));
    page.on('response', (res) => {
      if (res.status() >= 400) errors.push(`HTTP ${res.status()} ${res.url()}`);
    });
    page.on('console', (msg) => {
      if (msg.type() === 'error' && !msg.text().includes('Failed to load resource')) {
        errors.push(msg.text());
      }
    });

    await page.goto(`${GAME_URL}/?debug=1`, { waitUntil: 'domcontentloaded', timeout: 60000 });
    await page.waitForFunction(
      () => window.__kaliyuga3dQA?.getState().phase === 'title',
      null,
      { timeout: 60000 }
    );
    await page.waitForTimeout(900);

    const capture = async (name) => {
      const p = path.join(OUT_DIR, `${name}.png`);
      await page.screenshot({ path: p });
      shots.push(`${name}.png`);
    };

    await capture('01-3d-title-sanctum');

    await page.getByTestId('enter-sanctum-btn').click();
    await page.waitForFunction(
      () => window.__kaliyuga3dQA?.getState().phase === 'playing',
      null,
      { timeout: 10000 }
    );
    await page.waitForTimeout(950);
    await capture('02-3d-combat-stance');

    const strikeStyles = [
      { key: 'Digit1', style: 'agni', shot: '03-3d-agni-fire-cleave' },
      { key: 'Digit2', style: 'vajra', shot: '04-3d-vajra-thunder-cleave' },
      { key: 'Digit3', style: 'varuna', shot: '05-3d-varuna-water-cleave' },
      { key: 'Digit4', style: 'vayu', shot: '06-3d-vayu-wind-cleave' },
    ];

    for (const s of strikeStyles) {
      await page.waitForFunction(() => window.__kaliyuga3dQA?.getState().playerAction === 'idle', null, { timeout: 5000 });
      await page.keyboard.press(s.key);
      await page.waitForTimeout(120);
      await page.keyboard.press('KeyK');
      await page.waitForTimeout(210);
      await capture(s.shot);
    }

    // Perfect Parry test shot
    await page.waitForFunction(() => window.__kaliyuga3dQA?.getState().playerAction === 'idle', null, { timeout: 5000 });
    await page.evaluate(() => window.__kaliyuga3dQA.setupParryShot());
    await page.keyboard.press('ShiftLeft');
    await page.waitForTimeout(140);
    await capture('07-3d-perfect-parry');

    // Kala-Bhairava Susanoo + Crimson-Gold Cleave
    await page.evaluate(() => window.__kaliyuga3dQA.setupSusanooShot());
    await page.keyboard.press('KeyQ');
    await page.waitForTimeout(320);
    await page.keyboard.press('KeyK');
    await page.waitForTimeout(220);
    await capture('08-3d-susanoo-cleave');

    // Execution low-angle finisher
    await page.evaluate(() => {
      window.__kaliyuga3dQA.setStyle('agni');
      window.__kaliyuga3dQA.setupExecutionShot();
    });
    await page.keyboard.press('KeyF');
    await page.waitForTimeout(250);
    await capture('09-3d-execution-finisher');

    // Dundubhi Boss Duel
    await page.waitForFunction(() => window.__kaliyuga3dQA?.getState().playerAction === 'idle', null, { timeout: 5000 });
    await page.evaluate(() => window.__kaliyuga3dQA.awakenDundubhi());
    await page.waitForTimeout(900);
    await capture('10-3d-dundubhi-boss-duel');

    const finalState = await page.evaluate(() => window.__kaliyuga3dQA.getState());
    assert.equal(finalState.wave, 2);
    assert.equal(errors.length, 0, 'Console/page errors detected: ' + errors.join('; '));

    console.log(JSON.stringify({ passed: true, shots, errors }, null, 2));
  } finally {
    await browser.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
