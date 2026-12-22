// One paste box for a character code or an item: every way in ends at the same place. SHOTS=<dir> also saves pictures.
const { chromium } = require('playwright');
const fs = require('fs'), http = require('http'), path = require('path');
const ROOT = path.join(__dirname, '../..'), SITE = path.join(ROOT, 'buildbook/site');
const read = f => fs.readFileSync(path.join(ROOT, f), 'utf8').trim();
const GEMLING = read('builds/friend-gemling/pob-code.txt'), ORACLE = process.env.CODE ? fs.readFileSync(process.env.CODE, 'utf8').trim() : read('builds/flame-breath-oracle/optimized-pob-code.txt');
const RING = 'Item Class: Rings\nRarity: Rare\nTest Coil\nRuby Ring\n--------\nItem Level: 80\n--------\n+30% to Fire Resistance (implicit)\n--------\n+100 to maximum Life\n+30% to Cold Resistance\n';
const WEAPON = 'Item Class: Talismans\nRarity: Rare\nOld Claw\nVicious Talisman\n--------\nItem Level: 80\n--------\n80% increased Physical Damage\nAdds 20 to 40 Fire Damage\n';
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm' };
let fails = 0, page;
const check = (ok, what) => { console.log((ok ? 'ok    ' : 'FAIL  ') + what); if (!ok) fails++; };

(async () => {
  const srv = http.createServer((q, r) => {
    const f = path.join(SITE, decodeURIComponent(new URL(q.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
    if (!f.startsWith(SITE) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); }
    r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r);
  }).listen(0);
  const url = `http://localhost:${srv.address().port}/`, browser = await chromium.launch();
  const open = async (view = { width: 1300, height: 1000 }, scale = 1) => {
    const ctx = await browser.newContext({ viewport: view, serviceWorkers: 'block', deviceScaleFactor: scale }), p = await ctx.newPage();
    p.on('pageerror', e => check(false, 'page error: ' + e.message));
    await p.goto(url); await p.waitForSelector('#box'); return p;
  };
  const shot = async (p, name, sel) => { if (process.env.SHOTS) { await p.waitForTimeout(2600); await (sel ? p.locator(sel) : p).screenshot({ path: path.join(process.env.SHOTS, name + '.png') }); } };
  const text = (p, sel) => p.locator(sel).innerText();
  const verdict = async (p, item) => { await p.waitForFunction(n => { const t = document.querySelector('.lvTry'); return t && /Damage/.test(t.innerText) && t.innerText.includes(n); }, item, { timeout: 30000 }); return text(p, '.lvTry'); };
  const pageWide = (p, t) => p.evaluate(t => { const d = new DataTransfer(); d.setData('text', t); document.body.dispatchEvent(new ClipboardEvent('paste', { clipboardData: d, bubbles: true, cancelable: true })); }, t);

  let p = page = await open();
  check(await p.locator('#main textarea').count() === 1, 'one paste box on the page');
  await p.fill('#box', 'hello'); await p.waitForSelector('#pMsg .err');
  check(/isn't a character code/.test(await text(p, '#pMsg')) && await p.inputValue('#box') === 'hello', 'other text is explained and stays in the box');
  await p.fill('#box', 'https://maxroll.gg/poe2/pob/abc'); await p.waitForFunction(() => /link/.test(document.querySelector('#pMsg').innerText)); check(true, 'a link is explained');
  await p.fill('#box', ORACLE.slice(0, 900)); await p.waitForFunction(() => /could not be read/.test(document.querySelector('#pMsg').innerText)); check(true, 'half a code is explained');
  await p.fill('#box', RING); await p.waitForFunction(() => /is saved/.test(document.querySelector('#pMsg').innerText));
  check(/Estimate/.test(await text(p, '#cmpOut')), 'an item before the character gives an estimate');
  await p.fill('#box', ORACLE);
  check(/Damage/.test(await verdict(p, 'Test Coil')), 'then the code: the held item is checked exactly, no extra click');
  check(/Test Coil in Ring \d: damage [+−±]/.test(await text(p, '#pMsg')), 'the answer shows right under the box');
  check(await p.inputValue('#box') === '' && !/Estimate/.test(await text(p, '#cmpOut')) && /New item/.test(await text(p, '#cmpOut')), 'box is empty again, one verdict, items side by side');
  check(await p.locator('#main textarea').count() === 1, 'still one paste box');
  await shot(p, 'after', null);
  await pageWide(p, WEAPON);
  check(!/Test Coil/.test(await verdict(p, 'Old Claw')), 'Ctrl+V anywhere: a weapon replaces the ring');
  await p.click('[data-lv=keep]'); await p.waitForFunction(() => /Old Claw/.test(document.querySelector('#doll').innerText), null, { timeout: 30000 }); check(true, 'Keep it updates the gear board');
  await pageWide(p, 'Item Class: Bows\nRarity: Rare\nWrong Weapon\nWarmonger Bow\n--------\nItem Level: 80\n--------\n+20 to Strength\n');
  await p.waitForFunction(() => /more Dex needed/.test(document.querySelector('#pMsg').innerText), null, { timeout: 30000 }); check(true, 'missing attributes show with the answer');
  await pageWide(p, 'Item Class: Waystones\nRarity: Normal\nWaystone (Tier 6)\n--------\nItem Level: 80\n');
  await p.waitForSelector('#pMsg .err', { timeout: 30000 }); check(true, "something you can't wear is explained: " + await text(p, '#pMsg'));
  await pageWide(p, GEMLING);
  await p.waitForFunction(() => /Gemling/.test(document.querySelector('#pWho').innerText) && document.querySelector('.lvTop'), null, { timeout: 30000 });
  check(await p.locator('.char[aria-pressed=true]').innerText().then(t => /Gemling/.test(t)), "another character's code switches to that character");
  await p.context().close();

  p = page = await open();                                                       // the engine can't be fetched
  await p.route(/pob\.pack/, r => r.abort());
  await p.fill('#box', ORACLE); await p.waitForSelector('#live .err', { timeout: 30000 });
  await p.fill('#box', RING); await p.waitForFunction(() => /couldn't start/.test(document.querySelector('#pMsg').innerText));
  check(/Estimate/.test(await text(p, '#cmpOut')), 'without the engine an item still gets an estimate');
  await p.context().close();

  p = page = await open({ width: 390, height: 844 }, 2);
  await p.fill('#box', ORACLE); await p.waitForSelector('.lvTop', { timeout: 30000 });
  check(await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'fits a phone');
  await shot(p, 'phone', '#paste');
  await browser.close(); srv.close(); process.exit(fails ? 1 : 0);
})().catch(async e => { console.error(e.message, '\nmessage:', await page.innerText('#pMsg'), '\nlive:', (await page.innerText('#live')).slice(0, 600)); process.exit(1); });
