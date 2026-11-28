import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {mkdtemp, mkdir, readFile, writeFile, rm} from 'node:fs/promises';
import {dirname, resolve, join} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const output = join(root, 'output/qa');
await mkdir(output, {recursive: true});
const profile = await mkdtemp(join(output, 'datepicker-chrome-'));
const chrome = spawn(process.env.CGV_CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [
  '--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
  '--remote-debugging-port=0', `--user-data-dir=${profile}`, 'about:blank',
], {windowsHide: true, stdio: 'ignore'});
const delay = ms => new Promise(r => setTimeout(r, ms));
const results = [];
const liveURL = process.argv.find(a => a.startsWith('--url='))?.slice(6);
if (liveURL) assert.match(liveURL, /^http:\/\/127\.0\.0\.1:\d+$/);
let ws;
try {
  let port;
  for (let i = 0; i < 100; i++) {
    try { port = Number((await readFile(join(profile, 'DevToolsActivePort'), 'utf8')).split('\n')[0]); break; }
    catch { await delay(100); }
  }
  assert(port, 'Headless Chrome did not start');
  const tabs = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  ws = new WebSocket(tabs.find(t => t.type === 'page').webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {ws.onopen = resolve; ws.onerror = reject;});
  let id = 0;
  const pending = new Map();
  const errors = [];
  ws.onmessage = event => {
    const m = JSON.parse(event.data);
    if (m.id) {
      const task = pending.get(m.id); pending.delete(m.id);
      if (m.error) task.reject(new Error(JSON.stringify(m.error))); else task.resolve(m.result);
    } else if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails.text);
  };
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const n = ++id; pending.set(n, {resolve, reject}); ws.send(JSON.stringify({id: n, method, params}));
  });
  const evaluate = async expression => {
    const r = await send('Runtime.evaluate', {expression, returnByValue: true, awaitPromise: true});
    if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
    return r.result.value;
  };
  await send('Runtime.enable');
  await send('Page.enable');
  await send('Emulation.setDeviceMetricsOverride', {width:1440,height:1000,deviceScaleFactor:1,mobile:false});
  const js = await readFile(join(root, 'app/static/js/datepicker.js'), 'utf8');
  const css = await readFile(join(root, 'app/static/css/app.css'), 'utf8');
  const field = (name, iso, display) => `<div class="date-field" data-date-field style="width:240px">
    <input type="hidden" name="${name}" value="${iso}" data-date-iso>
    <input aria-label="${name}" value="${display}" data-date-display>
    <button type="button" data-date-toggle aria-expanded="false">Mở lịch</button>
    <div data-date-client-error hidden></div>
    <div class="date-popover" data-date-popover role="dialog" hidden></div>
  </div>`;
  const html = `<meta charset="utf-8"><style>${css}</style><form>
    ${field('tu_ngay', '2026-11-01', '01/11/2026')}
    ${field('den_ngay', '2026-12-31', '31/12/2026')}
    <p data-range-error hidden></p><button type="submit">Tìm</button></form><button id="outside" style="position:fixed;right:16px;top:16px">Ngoài lịch</button>
    <script>window.submits=0;document.querySelector('form').addEventListener('submit',e=>{e.preventDefault();window.submits++});</script>
    <script>${js}</script>`;
  if (liveURL) {
    await send('Page.navigate', {url: `${liveURL}/dang-nhap`});
    for (let i = 0; i < 100; i++) {
      if (await evaluate(`!!document.querySelector('[name=csrf_token]') && document.readyState === 'complete'`)) break;
      await delay(50);
    }
    const status = await evaluate(`(async()=>{const r=await fetch('/dang-nhap',{method:'POST',body:new URLSearchParams({csrf_token:document.querySelector('[name=csrf_token]').value,tai_khoan:'huy.dg@cgvdemo.vn',mat_khau:'Cgv@2026'})});return r.status})()`);
    assert.equal(status,200,'Seed employee login failed');
    await send('Page.navigate', {url: `${liveURL}/thong-ke?trang=doanh-thu&tu_ngay=2026-11-01&den_ngay=2026-12-31`});
  } else {
    await send('Page.navigate', {url: `data:text/html;charset=utf-8,${encodeURIComponent(html)}`});
  }
  for (let i = 0; i < 100; i++) {
    if (await evaluate(`!!window.CGVDate && document.readyState === 'complete'`)) break;
    await delay(30);
  }
  if (liveURL) await evaluate(`window.submits=0;document.querySelector('form.revenue-filter-card').addEventListener('submit',e=>{e.preventDefault();window.submits++})`);
  const from = '[data-date-field]:has([name="tu_ngay"])';
  const to = '[data-date-field]:has([name="den_ngay"])';
  const outside = liveURL ? '.page-title' : '#outside';
  const click = async selector => {
    const rect = await evaluate(`(() => {const e=document.querySelector(${JSON.stringify(selector)});e.scrollIntoView({block:'nearest'});const r=e.getBoundingClientRect();return {x:r.x+r.width/2,y:r.y+r.height/2}})()`);
    await send('Input.dispatchMouseEvent', {type:'mousePressed',button:'left',clickCount:1,...rect});
    await send('Input.dispatchMouseEvent', {type:'mouseReleased',button:'left',clickCount:1,...rect});
  };
  const check = async (name, fn) => {await fn(); results.push({name, pass: true}); console.log(`PASS ${name}`);};
  const screenshot = async name => {
    if (!liveURL) return;
    const r = await send('Page.captureScreenshot',{format:'png'});
    await writeFile(join(output,name),Buffer.from(r.data,'base64'));
  };
  const press = async key => {
    await send('Input.dispatchKeyEvent', {type: 'keyDown', key, code: key, windowsVirtualKeyCode: key === 'Enter' ? 13 : 27,
      ...(key === 'Enter' ? {text: '\r', unmodifiedText: '\r'} : {})});
    await send('Input.dispatchKeyEvent', {type: 'keyUp', key, code: key, windowsVirtualKeyCode: key === 'Enter' ? 13 : 27});
  };
  await check('month arrows keep calendar open across year boundary', async () => {
    await click(`${to} [data-date-toggle]`);
    await click(`${to} [aria-label="Tháng sau"]`);
    assert.equal(await evaluate(`document.querySelector('${to} [data-date-popover]').hidden`), false, 'Month navigation closed the calendar');
    assert.equal(await evaluate(`document.querySelector('${to} .cal-title').textContent`), 'Tháng 1, 2027');
    await click(`${to} [aria-label="Tháng trước"]`);
    assert.equal(await evaluate(`document.querySelector('${to} [data-date-popover]').hidden`), false);
    assert.equal(await evaluate(`document.querySelector('${to} .cal-title').textContent`), 'Tháng 12, 2026');
    assert.equal(await evaluate(`document.querySelector('${to} [data-date-iso]').value`), '2026-12-31');
    assert.equal(await evaluate('window.submits'), 0);
  });
  if (!process.argv.includes('--repro-only')) {
    await check('title chooses month and year without changing value until day selection', async () => {
      await click(`${to} .cal-title`);
      assert.equal(await evaluate(`document.querySelectorAll('${to} .cal-month').length`), 12);
      await evaluate(`const year=document.querySelector('${to} .cal-year-select');year.value='2024';year.dispatchEvent(new Event('change',{bubbles:true}));`);
      await click(`${to} [data-cal-month="2"]`);
      assert.equal(await evaluate(`document.querySelector('${to} .cal-title').textContent`), 'Tháng 2, 2024');
      assert.equal(await evaluate(`document.querySelector('${to} [data-date-iso]').value`), '2026-12-31');
      await click(`${to} [aria-label="29/02/2024"]`);
      assert.equal(await evaluate(`document.querySelector('${to} [data-date-display]').value`), '29/02/2024');
      assert.equal(await evaluate(`document.querySelector('${to} [data-date-iso]').value`), '2024-02-29');
      assert.equal(await evaluate(`document.querySelector('${to} [data-date-popover]').hidden`), true);
    });
    await check('keyboard navigation retains focus and Escape returns to opener', async () => {
      await click(`${to} [data-date-toggle]`);
      await evaluate(`document.querySelector('${to} [aria-label="Tháng sau"]').focus()`);
      await press('Enter');
      assert.equal(await evaluate(`document.querySelector('${to} .cal-title').textContent`), 'Tháng 3, 2024');
      assert.equal(await evaluate(`document.activeElement.getAttribute('aria-label')`), 'Tháng sau');
      await press('Enter');
      assert.equal(await evaluate(`document.querySelector('${to} .cal-title').textContent`), 'Tháng 4, 2024');
      await press('Escape');
      assert.equal(await evaluate(`document.querySelector('${to} [data-date-popover]').hidden`), true);
      assert.equal(await evaluate(`document.activeElement === document.querySelector('${to} [data-date-toggle]')`), true);
    });
    await check('only one calendar opens and outside click closes it', async () => {
      await click(`${to} [data-date-toggle]`);
      await click(`${from} [data-date-toggle]`);
      assert.equal(await evaluate(`document.querySelector('${to} [data-date-popover]').hidden`), true);
      assert.equal(await evaluate(`document.querySelector('${from} [data-date-popover]').hidden`), false);
      await click(outside);
      assert.equal(await evaluate(`document.querySelector('${from} [data-date-popover]').hidden`), true);
    });
    await click(`${from} [data-date-toggle]`);
    await click(`${from} .cal-title`);
    await screenshot('datepicker-live-months-1440.png');
    await click(outside);
    await check('manual dates and invalid ranges keep original validation', async () => {
      const result = await evaluate(`(() => {
        const d=document.querySelector('${to} [data-date-display]');
        d.value='31/02/2026';d.dispatchEvent(new Event('blur'));
        const invalid=d.getAttribute('aria-invalid')==='true';
        d.value='1/12/2026';d.dispatchEvent(new Event('blur'));
        const normalized=d.value==='01/12/2026' && document.querySelector('${to} [data-date-iso]').value==='2026-12-01';
        const f=document.querySelector('${from} [data-date-display]');f.value='02/12/2026';f.dispatchEvent(new Event('input',{bubbles:true}));
        const event=new Event('submit',{bubbles:true,cancelable:true});f.closest('form').dispatchEvent(event);
        return {invalid,normalized,rangeError:document.querySelector('[data-range-error]').textContent};
      })()`);
      assert(result.invalid); assert(result.normalized); assert.match(result.rangeError, /Từ ngày/);
    });
    await check('calendar fits a phone viewport', async () => {
      await send('Emulation.setDeviceMetricsOverride', {width:390,height:844,deviceScaleFactor:1,mobile:false});
      await click(`${from} [data-date-toggle]`);
      await click(`${from} .cal-title`);
      const rect=await evaluate(`(() => {const r=document.querySelector('${from} [data-date-popover]').getBoundingClientRect();return {left:r.left,right:r.right,width:innerWidth}})()`);
      assert(rect.left>=0 && rect.right<=rect.width);
      await screenshot('datepicker-live-months-390.png');
    });
    assert.deepEqual(errors, [], 'Browser JavaScript exceptions');
  }
} finally {
  await writeFile(join(output, `datepicker-${liveURL ? 'live' : process.argv.includes('--repro-only') ? 'repro' : 'results'}.json`), JSON.stringify(results,null,2));
  if (ws) ws.close();
  const exited = new Promise(resolve => chrome.once('exit', resolve));
  chrome.kill(); await Promise.race([exited, delay(3000)]);
  assert(profile.startsWith(output + '/') || profile.startsWith(output + '\\'));
  await rm(profile, {recursive:true, force:true, maxRetries:8, retryDelay:150}).catch(() => {});
}
