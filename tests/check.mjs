#!/usr/bin/env node
// Opens the mall in a headless browser, walks into every open shop and checks where the door leads.
//   npm install && node tests/check.mjs [http://localhost:8130]
// No shop is really visited: each shop's address is answered by a stand-in page here. Screenshots go to tests/shots/.
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import puppeteer, { KnownDevices } from 'puppeteer-core';
const base = process.argv[2] ?? 'http://localhost:8130', exe = process.env.CHROME ?? (process.platform === 'win32' ? 'C:/Program Files/Google/Chrome/Application/chrome.exe' : '/usr/bin/google-chrome');
const shots = path.join(import.meta.dirname, 'shots'); fs.mkdirSync(shots, { recursive: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms)); let failed = 0;
const say = (ok, name, extra = '') => { if (!ok) failed++; console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${extra ? '  ' + extra : ''}`); };
const head = (p, h = {}) => fetch(base + p, { headers: h, redirect: 'manual' });
const data = await (await head('/mall.json')).json(), page = await (await head('/room/')).text();
say((await head('/healthz')).status === 200, 'health check');
say((await head('/nothing.js')).status === 404, 'missing file is a 404');
const w = await head('/engine/' + /engine\/([0-9a-f]+)\//.exec(page)[1] + '/godot.wasm', { 'Accept-Encoding': 'br' });
say(w.headers.get('content-encoding') === 'br' && /immutable/.test(w.headers.get('cache-control')), 'engine is compressed and cached for good', `${(+w.headers.get('content-length') / 1e6).toFixed(1)} MB`);
const csp = (await head('/room/')).headers.get('content-security-policy') ?? ''; say(/frame-ancestors 'none'/.test(csp) && !/'unsafe-eval'/.test(csp), 'page rules are tight');
say(data.shops.every((s) => /^https:/.test(s.url) || /^http:\/\/localhost/.test(s.url)), 'every address is https');

const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'mall-check-'));
const b = await puppeteer.launch({ executablePath: exe, headless: true, userDataDir: profile, protocolTimeout: 180000, defaultViewport: { width: 1280, height: 720 },
  args: ['--enable-gpu', '--ignore-gpu-blocklist', ...(process.platform === 'win32' ? ['--use-angle=d3d11'] : []), '--mute-audio', '--no-first-run'] });
const errors = []; let visited = null;
const open = async (url, device) => {
  const p = await b.newPage(); if (device) await p.emulate(KnownDevices[device]); await p.setRequestInterception(true);
  p.on('request', (r) => { if (r.url().startsWith(base) || /^(data|blob):/.test(r.url())) return r.continue(); if (r.isNavigationRequest()) { visited = r.url(); return r.respond({ contentType: 'text/html', body: '<h1>stand-in shop</h1>' }); } if (r.url().endsWith('/favicon.ico')) return r.respond({ status: 204 }); errors.push('asked another site for ' + r.url()); r.abort(); });
  p.on('pageerror', (e) => errors.push(e.message)); p.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  await p.goto(base + url); return p;
};
const room = async (p) => { await p.waitForFunction(() => window.mall?.started, { timeout: 60000 }); await sleep(800); };
let p = await open('/'); await sleep(300); say(p.url().endsWith('/room/'), 'a computer starts in the 3D hall'); await room(p); await p.screenshot({ path: path.join(shots, 'hall.png') });
const fps = await p.evaluate(() => new Promise((r) => { let n = 0; const t = performance.now(); (function k() { n++; performance.now() - t < 2000 ? requestAnimationFrame(k) : r(n / 2); })(); })); say(fps > 25, 'the hall runs smoothly', `${fps.toFixed(0)} fps`);
for (const s of data.shops) {
  visited = null; await p.evaluate((id) => mall.onGoto(id, 1.6), s.id); await sleep(300); await p.screenshot({ path: path.join(shots, `front-${s.id}.png`) });
  await p.keyboard.down('KeyW'); await sleep(2300); await p.keyboard.up('KeyW').catch(() => {}); await sleep(900);
  if (s.soon) { say(visited === null, `${s.id}: closed, so walking at it goes nowhere`); await p.keyboard.press('KeyE'); await sleep(1200); say(visited === null, `${s.id}: E goes nowhere either`); continue; }
  say(visited === s.url, `${s.id}: walking in opens ${s.host}`, visited === s.url ? '' : `went to ${visited}`);
  visited = null; await p.goBack(); await room(p); await sleep(1500); say(visited === null && /\/room\//.test(p.url()), `${s.id}: Back returns to the hall and stays there`);
}
await p.close();
const first = data.shops.find((s) => !s.soon);
p = await open(`/?from=${first.id}`); await sleep(300); say(p.url().endsWith(`/room/#at=${first.id}`), "coming from a shop starts outside its door"); await room(p); await p.screenshot({ path: path.join(shots, 'from-shop.png') }); await p.close();
p = await open('/?from=%3Cscript%3E'); await sleep(300); say(!/script/.test(p.url()), 'a made-up ?from= is ignored'); await p.close();
p = await open('/', 'Pixel 5'); await sleep(600);
say(p.url().endsWith('/list/'), 'a phone starts at the plain menu'); say(await p.evaluate((n) => document.querySelectorAll('.shop').length === n && document.documentElement.scrollWidth <= innerWidth, data.shops.length), 'the menu shows every shop and fits'); await p.screenshot({ path: path.join(shots, 'phone-menu.png') });
say(await p.evaluate((l) => l.filter((s) => s.soon).every((s) => !document.getElementById(`s-${s.id}`).href), data.shops), "shops that aren't open have no link"); await p.close();
const real = errors.filter((e) => !/favicon/.test(e)); say(!real.length, 'no errors, and nothing loaded from other sites', real.slice(0, 3).join('; '));
await b.close().catch(() => {}); try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5 }); } catch {}
console.log(failed ? `${failed} failed` : 'all good'); process.exit(failed ? 1 : 0);
