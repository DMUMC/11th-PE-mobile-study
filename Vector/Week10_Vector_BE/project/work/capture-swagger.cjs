const { resolve } = require('node:path');
const { mkdirSync, writeFileSync } = require('node:fs');
const { createRequire } = require('node:module');
require('ts-node/register');
const tools = createRequire(
  resolve(__dirname, '../tools/swagger/package.json'),
);
const { chromium } = tools('playwright-core');
const { createFixture, send } = require('../test/support/fixture.ts');
async function main() {
  const out = resolve(__dirname, '../../screenshots');
  mkdirSync(out, { recursive: true });
  const fixture = await createFixture();
  let browser;
  const records = [];
  try {
    browser = await chromium.launch({
      executablePath:
        process.env.CHROME_PATH ||
        '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
      headless: true,
    });
    const page = await browser.newPage({
      viewport: { width: 1440, height: 1050 },
      deviceScaleFactor: 1,
    });
    await page.route('http://fixture.local/**', async (route) => {
      try {
        const req = route.request(),
          path = new URL(req.url()).pathname,
          body = req.postData() ? JSON.parse(req.postData()) : undefined,
          token = req.headers().authorization?.replace(/^Bearer\s+/i, '');
        const response = await send(
          fixture.app.getHttpServer(),
          req.method(),
          path,
          body,
          token,
        );
        if (path === '/favorites' && req.method() === 'POST')
          records.push({
            request: {
              method: req.method(),
              path,
              body,
              authorization: 'Bearer [REDACTED]',
            },
            response: { status: response.status, body: response.body },
          });
        await route.fulfill({
          status: response.status,
          contentType: response.headers['content-type'] || 'text/plain',
          body: response.raw,
        });
      } catch (e) {
        await route.fulfill({ status: 500, body: String(e) });
      }
    });
    await page.goto('http://fixture.local/docs');
    await page.locator('.opblock').first().waitFor();
    await page.evaluate(() => {
      const b = document.createElement('div');
      b.textContent =
        'Actual Swagger UI / Nest HTTP pipeline / fixture repositories (not live MySQL)';
      b.style.cssText =
        'padding:12px;background:#fff3cd;text-align:center;font:16px sans-serif';
      document.body.prepend(b);
    });
    await page.screenshot({
      path: resolve(out, '01_swagger_overview.png'),
      fullPage: true,
    });
    const operation = page
      .locator('.opblock.opblock-post')
      .filter({ hasText: '즐겨찾기 등록' })
      .first();
    await operation.locator('.opblock-summary').click();
    await operation.locator('.opblock-body').waitFor();
    await operation.screenshot({
      path: resolve(out, '02_swagger_favorite_expanded.png'),
    });
    await page.locator('.auth-wrapper button').click();
    const dialog = page.locator('.dialog-ux');
    await dialog.locator('input').first().fill(fixture.token);
    await dialog
      .getByRole('button', { name: 'Authorize', exact: true })
      .click();
    await dialog.getByRole('button', { name: 'Close', exact: true }).click();
    await operation
      .getByRole('button', { name: 'Try it out', exact: true })
      .click();
    await operation
      .locator('textarea')
      .fill(JSON.stringify({ movieId: 550 }, null, 2));
    for (const [status, file] of [
      [201, '03_swagger_favorite_201.png'],
      [409, '04_swagger_favorite_409.png'],
    ]) {
      await operation
        .getByRole('button', { name: 'Execute', exact: true })
        .click();
      await operation
        .locator('.live-responses-table .response-col_status')
        .filter({ hasText: String(status) })
        .waitFor();
      if (records.at(-1)?.response.status !== status)
        throw Error('Unexpected response');
      await page.evaluate(() =>
        document.querySelectorAll('.curl-command').forEach((e) => {
          e.textContent = e.textContent.replace(
            /Bearer [A-Za-z0-9._-]+/g,
            'Bearer [REDACTED]',
          );
        }),
      );
      await operation.screenshot({ path: resolve(out, file) });
    }
    writeFileSync(
      resolve(__dirname, '../../evidence/swagger-responses.json'),
      JSON.stringify(records, null, 2),
    );
    console.log('Four actual Swagger UI captures saved (fixture repository).');
  } finally {
    await browser?.close();
    await fixture.close();
  }
}
main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
