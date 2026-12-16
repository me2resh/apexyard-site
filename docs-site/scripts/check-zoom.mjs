#!/usr/bin/env node
// Browser check for the click-to-zoom dialog (#318, AgDR-0025).
//
// Serves dist/ with scripts/serve.mjs and drives headless Chromium
// (playwright-core). For each page and colour scheme it checks:
//   - a click on a diagram image opens a modal dialog named by the alt text;
//   - the focus moves to the close button, and Tab keeps it in the dialog;
//   - Esc closes the dialog and the focus goes back to the image link;
//   - a click on the backdrop closes it too;
//   - with reduced motion, the dialog has no animation.
//
// Run "npm run build" first. Usage: node scripts/check-zoom.mjs

import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const PORT = 4471;
const PAGES = ['reference/skills/c4', 'reference/skills/feature-diagram'];

const server = spawn(process.execPath, [path.join(ROOT, 'scripts', 'serve.mjs'), String(PORT)], { stdio: 'ignore' });
const failures = [];
const check = (ok, what) => { if (!ok) failures.push(what); };

try {
  const browser = await chromium.launch({ executablePath: process.env.DIAGRAMS_CHROMIUM || undefined });
  for (let i = 0; i < 40; i++) {
    try { if ((await fetch(`http://127.0.0.1:${PORT}/docs/`)).ok) break; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 250));
  }
  for (const scheme of ['light', 'dark']) {
    for (const motion of ['no-preference', 'reduce']) {
      const ctx = await browser.newContext({ colorScheme: scheme, reducedMotion: motion, viewport: { width: 1280, height: 900 } });
      const page = await ctx.newPage();
      for (const slug of PAGES) {
        const at = `${slug} (${scheme}, ${motion})`;
        await page.goto(`http://127.0.0.1:${PORT}/docs/${slug}`, { waitUntil: 'networkidle' });
        // The first block image and the first image in a document card.
        for (const sel of ['figure.diagram:not(.diagram-top) a', '.doc-diagram a']) {
          const link = page.locator(sel).first();
          if (!(await link.count())) continue;
          const alt = await link.locator('img').getAttribute('alt');
          await link.scrollIntoViewIfNeeded();
          await link.click();
          const dialog = page.locator('dialog.dz-dialog');
          check(await dialog.evaluate((d) => d.open), `${at} ${sel}: the dialog opens`);
          check((await dialog.getAttribute('role')) === 'dialog' && (await dialog.getAttribute('aria-modal')) === 'true', `${at}: role and aria-modal`);
          check((await dialog.getAttribute('aria-label')) === alt, `${at}: the dialog name is the alt text`);
          check(await page.evaluate(() => document.activeElement.classList.contains('dz-close')), `${at}: the focus is on the close button`);
          await page.keyboard.press('Tab');
          await page.keyboard.press('Shift+Tab');
          check(await page.evaluate(() => !!document.activeElement.closest('dialog.dz-dialog')), `${at}: Tab keeps the focus in the dialog`);
          const anim = await dialog.evaluate((d) => getComputedStyle(d).animationName);
          check(motion === 'reduce' ? anim === 'none' : anim !== 'none', `${at}: the animation follows the motion setting (${anim})`);
          await page.keyboard.press('Escape');
          check(!(await dialog.evaluate((d) => d.open)), `${at}: Esc closes the dialog`);
          check(await link.evaluate((a) => document.activeElement === a), `${at}: the focus goes back to the image link`);
          await link.click();
          await page.mouse.click(8, 450);
          check(!(await dialog.evaluate((d) => d.open)), `${at}: a click on the backdrop closes the dialog`);
        }
      }
      await ctx.close();
    }
  }
  await browser.close();
} finally {
  server.kill();
}

if (failures.length) {
  console.error(`check-zoom: ${failures.length} failure(s):\n  ${failures.join('\n  ')}`);
  process.exit(1);
}
console.log(`check-zoom: ok (${PAGES.length} pages, 2 colour schemes, 2 motion settings)`);
