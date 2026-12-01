const assert = require('node:assert/strict');
const { chromium } = require('playwright');

async function main() {
  const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium' });
  try {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    // The static page is loaded normally. Keep authentication and production fixtures out of this UI smoke test.
    await page.route('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm', route => route.fulfill({
      contentType: 'text/javascript',
      body: `
        export function createClient() {
          return { auth: {
            getUser: async () => ({ data: { user: null } }),
            getSession: async () => ({ data: { session: null } }),
            onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }),
          } };
        }
      `,
    }));
    const url = process.env.ATC_TEST_URL || 'http://localhost:8143';
    await page.goto(url + '/?ref=0123456789abcdef0123456789abcdef', { waitUntil: 'domcontentloaded' });
    await page.locator('#notificationToggle').click();
    await page.waitForFunction(() => document.getElementById('atcBellStatus').textContent.includes('Sign in'));
    assert.equal(await page.locator('#notificationToggle').getAttribute('aria-expanded'), 'true');
    await page.keyboard.press('Escape');
    assert.equal(await page.locator('#notificationToggle').getAttribute('aria-expanded'), 'false');
    assert.equal(await page.locator('#atcReferralCode').inputValue(), '0123456789abcdef0123456789abcdef');
    assert.equal(await page.locator('#jobExpiry').inputValue(), '30');
    assert.deepEqual(await page.locator('#jobExpiry option').evaluateAll(options => options.map(option => option.value)), ['7', '14', '30', '60']);
    assert.equal(await page.locator('#atcAdmin').isVisible(), false);
    assert.equal(await page.locator('#markNotificationsRead').isVisible(), false);
    assert.deepEqual(errors, []);
    console.log('Mobile landing page and launch controls passed');
  } finally {
    await browser.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
