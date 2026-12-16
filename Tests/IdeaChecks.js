// Run with Node, Playwright and Google Chrome. All drafts live in temporary browser contexts.
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { join } = require('node:path');
const { chromium } = require('playwright');
const { createBook, pairing } = require('../Tools/idea_book');
const fs = require('node:fs');

const book = pathToFileURL(join(__dirname, '../Design/Agents/Ideas.html')).href;
const note = '  Two seconds → one\nKeep the wave! <b>♥</b>  ';

async function check(browser) {
  const page = await browser.newPage();
  const errors = [];
  page.on('pageerror', error => errors.push(error));
  page.setDefaultTimeout(4000);
  // Exercise clipboard success without changing the system clipboard.
  await page.addInitScript(() => Object.defineProperty(navigator, 'clipboard', {
    value: {writeText(text) { window.copied = text; }}
  }));
  await page.goto(book);
  const ids = await page.locator('article').evaluateAll(rows => rows.map(row => row.id));
  assert.ok(ids.length >= 12 && ids.every(id => /^[A-Z]\d{2}$/.test(id)));
  assert.equal(ids.length, new Set(ids).size);
  assert.ok(await page.evaluate(() => [...document.images].every(img => img.naturalWidth)));
  const copy = page.locator('#A06 button');
  const mode = page.locator('#A06 select');
  assert.ok(await copy.isDisabled());
  const outline = () => page.locator('#A06').evaluate(row => getComputedStyle(row).borderColor);
  const unchecked = await outline();
  for (const [id, text] of [['A03','Keep this private'], ['A06',note]]) {
    await page.locator('#' + id + ' input').check();
    await page.locator('#' + id + ' textarea').fill(text);
  }
  assert.notEqual(await outline(), unchecked);
  await mode.selectOption('Design & build');
  await page.reload();
  assert.equal(await mode.inputValue(), 'Design only');
  await page.getByRole('button', {name:'Shortlist · 2'}).click();
  assert.equal(await page.locator('article:visible').count(), 2);
  await copy.click();
  const brief = await page.evaluate(() => window.copied);
  assert.match(brief, /A06 · Sticky Anemone/);
  assert.match(brief, /Design only/);
  assert.ok(brief.endsWith('\n' + note));
  assert.doesNotMatch(brief, /A03|Keep this private/);
  await mode.selectOption('Design & build');
  await copy.click();
  assert.match(await page.evaluate(() => window.copied), /Design & build/);
  const download = page.waitForEvent('download');
  await page.locator('#backup').click();
  const backup = await (await download).path();
  await page.locator('#A06 textarea').fill('edited');
  await page.locator('#A06 input').uncheck();
  assert.equal(await page.locator('article:visible').count(), 1);
  await page.locator('#file').setInputFiles({name:'bad.json', mimeType:'application/json',
    buffer:Buffer.from('{"drafts":{"A06":{"notes":"lost"}}}')});
  await page.getByText(/Cannot restore/).waitFor();
  assert.equal(await page.locator('#A06 textarea').inputValue(), 'edited');
  page.once('dialog', dialog => dialog.accept());
  await page.locator('#file').setInputFiles(backup);
  await page.getByText(/Restored \d+ ideas/).waitFor();
  assert.equal(await mode.inputValue(), 'Design only');
  await page.reload();
  assert.equal(await page.locator('#A06 textarea').inputValue(), note);
  assert.ok(await page.locator('#A06 input').isChecked());
  await page.getByRole('button', {name:'Traps'}).click();
  assert.equal(await page.locator('article:visible:not([data-group="Traps"])').count(), 0);
  for (const id of ['A05', 'A06', 'A07']) assert.ok(await page.locator('#' + id).isVisible());
  const partial = JSON.parse(require('node:fs').readFileSync(backup, 'utf8'));
  partial.drafts = {A06: {checked:true, notes:'new note'}};
  page.once('dialog', dialog => dialog.accept());
  await page.locator('#file').setInputFiles({name:'partial.json', mimeType:'application/json',
    buffer:Buffer.from(JSON.stringify(partial))});
  await page.getByText('Restored 1 idea.').waitFor();
  assert.equal(await page.locator('#A06 textarea').inputValue(), 'new note');
  assert.equal(await page.locator('#A03 textarea').inputValue(), 'Keep this private');

  const mobile = await browser.newPage({viewport:{width:320,height:680}});
  mobile.on('pageerror', error => errors.push(error));
  await mobile.addInitScript(() => {
    Object.defineProperty(window, 'localStorage', {get() { throw new Error('blocked'); }});
    Object.defineProperty(navigator, 'clipboard', {value:undefined});
  });
  await mobile.goto(book);
  assert.match(await mobile.locator('#storage').textContent(), /Back up/);
  assert.ok(await mobile.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  await mobile.locator('#A06 input').check();
  await mobile.locator('#A06 textarea').fill(note);
  await mobile.locator('#A06 button').click();
  assert.equal(await mobile.locator('dialog[open] textarea').inputValue(), brief);
  assert.deepEqual(errors, []);
}

async function checkDirect(browser) {
  const thread = '00000000-0000-0000-0000-000000000001';
  const receipts = fs.mkdtempSync(join(require('node:os').tmpdir(),'aquarium-test-'));
  const sent = [];
  const server = createBook({thread, receipts, deliver:async (to, message) => {
    sent.push({to,message});
    if (message.includes('timeout test')) throw Error('timeout');
    return 'queued-open';
  }});
  try {
    await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
    const url = 'http://127.0.0.1:' + server.address().port;
    const livePairing = await (await fetch(url + '/health')).text();
    assert.equal(livePairing, pairing(thread));
    assert.notEqual(livePairing, pairing(thread.slice(0,-1) + '2'));
    const page = await browser.newPage({viewport:{width:320,height:750}});
    page.setDefaultTimeout(4000);
    await page.goto(url);
    const token = await page.locator('meta[name=bridge]').getAttribute('content');
    const headers = {'origin':url, 'content-type':'application/json','x-idea-token':token};
    const draft = {id:'A06', notes:note, mode:'Design only'};
    const post = (data, overrides={}) => page.request.post(url+'/send', {headers:{...headers,...overrides}, data});
    assert.equal((await post(draft, {origin:'null'})).status(),403);
    assert.equal((await post(draft, {'x-idea-token':'wrong'})).status(),403);
    for (const bad of [{id:'?00'}, {thread:'other'}, {mode:'build'}, {notes:{}}]) {
      assert.equal((await post({...draft,...bad})).status(),400);
    }
    assert.equal(sent.length,0);
    await page.locator('#A03 textarea').fill('private');
    await page.locator('#A06 input').check();
    await page.locator('#A06 textarea').fill(note);
    const send = page.getByRole('button',{name:'Send A06 to agents'});
    await send.click();
    const status = page.locator('#A06 .delivery');
    await status.getByText(/Automatic resume/).waitFor();
    assert.equal(sent.length,1);
    assert.equal(sent[0].to,thread);
    assert.ok(sent[0].message.endsWith(note));
    assert.match(sent[0].message,/Sticky Anemone/);
    assert.doesNotMatch(sent[0].message,/private|A03/);
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    await page.reload();
    await send.click();
    await status.getByText(/queued/).waitFor();
    assert.equal(sent.length,1);
    await page.locator('#A06 select').selectOption('Design & build');
    page.once('dialog', d => d.dismiss());
    await send.click();
    assert.equal(sent.length,1);
    page.once('dialog', d => d.accept());
    await send.click();
    await status.getByText(/build queued/).waitFor();
    assert.equal(sent.length,2);
    assert.match(sent[1].message,/Design & build/);
    const uncertain = {...draft,notes:'timeout test'};
    for (let i=0;i<2;i++) assert.equal(await (await post(uncertain)).text(),'uncertain');
    assert.equal(sent.length,3);
    await page.close();
  } finally {
    server.close();
    fs.rmSync(receipts,{recursive:true});
  }
}

(async () => {
  const browser = await chromium.launch({channel:'chrome', chromiumSandbox:true});
  try {
    await check(browser);
    await checkDirect(browser);
    console.log('Idea book checks passed');
  } finally {
    await browser.close();
  }
})();
