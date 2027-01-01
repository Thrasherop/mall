#!/usr/bin/env node
// Puts the finished site into dist/. Needs only Node 20+.
//   node tools/build.mjs [--fast] [--no-local]
// shops.local.json (not committed) can override a shop's fields by id, for trying things on this computer.
import fs from 'node:fs'; import path from 'node:path'; import zlib from 'node:zlib'; import { createHash } from 'node:crypto'; import { execFileSync } from 'node:child_process'; import { floorPlan } from './floor.mjs';
const ROOT = path.resolve(import.meta.dirname, '..'), R = (...p) => path.join(ROOT, ...p), D = (...p) => path.join(ROOT, 'dist', ...p);
const FAST = process.argv.includes('--fast'), LOCAL = !process.argv.includes('--no-local');
const json = (f) => JSON.parse(fs.readFileSync(f, 'utf8')), sha = (b) => createHash('sha256').update(b).digest('hex');
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]);
const LOOKS = ['neon', 'books', 'blocks', 'gallery', 'stable', 'plain'], problems = [], arg = (n) => { const i = process.argv.indexOf(n); return i < 0 ? null : path.resolve(process.argv[i + 1]); };
// The finished arcade site, if it's at hand: the mall serves it under arcade/ and can then share its engine files.
const ARCADE = arg('--arcade') ?? (LOCAL && fs.existsSync(R('../arcade/dist/room.json')) ? R('../arcade/dist') : null);

const data = json(R('shops.json')), local = LOCAL && fs.existsSync(R('shops.local.json')) ? json(R('shops.local.json')) : {};
const seen = new Set(), units = new Set();
const shops = data.shops.map((s) => ({ ...s, ...local[s.id] })).map((s) => {
  const bad = (m) => problems.push(`${s.id ?? '(no id)'}: ${m}`);
  if (!/^[a-z0-9][a-z0-9-]{1,40}$/.test(s.id ?? '')) bad('"id" must be lowercase letters, digits and dashes');
  if (seen.has(s.id)) bad('this id is used twice'); seen.add(s.id);
  for (const k of ['name', 'sign', 'tagline']) if (typeof s[k] !== 'string' || !s[k]) bad(`"${k}" is missing`);
  if ((s.sign ?? '').length > 16) bad('"sign" is too long to read from across the hall (16 letters at most)');
  if (!LOOKS.includes(s.look)) bad(`"look" must be one of ${LOOKS.join(', ')}`);
  if (!Array.isArray(s.colors) || s.colors.length !== 2 || !s.colors.every((c) => /^#[0-9a-f]{6}$/i.test(c))) bad('"colors" must be two colours like "#2a1259"');
  if (s.unit != null && !(Number.isInteger(s.unit) && s.unit > 0 && s.unit <= 40)) bad('"unit" must be a whole number from 1');
  const floors = [s.floor ?? 1].flat(), wide = s.wide ?? 1; if (!floors.length || floors.some((f) => f !== 1 && f !== 2) || new Set(floors).size !== floors.length) bad('"floor" must be 1, 2 or [1, 2]');
  if (![1, 2, 3].includes(wide)) bad('"wide" must be 1, 2 or 3 units'); if ((wide > 1 || floors.length > 1) && !(s.unit && s.room)) bad('a shop with several units needs a "room" and a fixed "unit"');
  if (s.unit) for (const f of floors) for (let w = 0; w < wide; w++) { const u = `${f}/${s.unit + 2 * w}`; if (units.has(u)) bad(`another shop already has unit ${s.unit + 2 * w} on floor ${f}`); units.add(u); }
  // A shop is a room of the mall ("room"), another website ("url"), or not open yet ("soon").
  if (!s.soon && !s.room === !s.url) bad('needs either "room" or "url" (or "soon": true)');
  if (s.room && !/^[a-z0-9-]+$/.test(s.room)) bad('"room" must be a folder name on this site');
  if (s.room && !/^[a-z0-9/-]+\/$/.test(s.list ?? '')) bad('a room needs "list": where the plain menu leads, such as "arcade/list/"');
  // Only https, so a typo can't turn a door into a script or an unprotected page. Local overrides may use this computer.
  let u = null; if (s.url) try { u = new URL(s.url); } catch { bad('"url" is not a full address'); }
  if (u && u.protocol !== 'https:' && !(local[s.id]?.url && /^(localhost|127\.0\.0\.1)$/.test(u.hostname))) bad('"url" must start with https://');
  if (s.members?.url && !/^https:/.test(s.members.url)) bad('"members.url" must start with https://');
  if (u && (u.username || u.password)) bad('"url" must not contain a user name or password');
  return { id: s.id, name: s.name, sign: s.sign, tagline: s.tagline, look: s.look, colors: s.colors, floor: floors[0], floors, wide, unit: s.unit ?? 0, room: s.room ?? '', list: s.list ?? '', url: u?.href ?? '', host: u?.host ?? '', signin: !!s.signin, soon: !!s.soon, ...(s.members ? { members: { name: s.members.name, about: s.members.about, url: s.members.url ?? '', host: s.members.url ? new URL(s.members.url).host : '', soon: !!s.members.soon } } : {}) };
});
const empty = Number.isInteger(data.emptyUnits) ? data.emptyUnits : 0;
if (problems.length) { console.error('Problems in shops.json:\n' + problems.map((p) => '  - ' + p).join('\n')); process.exit(1); }

const place = R('node_modules/roomkit/roomkit.mjs'); if (fs.existsSync(place)) execFileSync(process.execPath, [place], { cwd: ROOT, stdio: 'inherit' });      // the room kit from package-lock.json, or the folder it was pointed at
if (!fs.existsSync(R('site/kit/VERSION'))) { console.error("The room kit isn't here yet: run npm ci"); process.exit(1); }
fs.rmSync(D(), { recursive: true, force: true }); fs.cpSync(R('site'), D(), { recursive: true });
const room = fs.existsSync(R('room/build/index.html'));
if (fs.readFileSync(R('site/kit/VERSION'), 'utf8') !== fs.readFileSync(R('room/kit/VERSION'), 'utf8')) { console.error('site/kit and room/kit are different versions: run npm ci'); process.exit(1); }
if (room) {
  fs.cpSync(R('room/build'), D('room'), { recursive: true, filter: (f) => !f.endsWith('.import') });
  // The engine is ~40 MB and rarely changes: give it a name made from its contents so browsers can keep it for good.
  const own = ['.js', '.wasm', '.audio.worklet.js', '.audio.position.worklet.js'], page = D('room/index.html'); let html = fs.readFileSync(page, 'utf8');
  const m = /const GODOT_CONFIG = (\{.*?\});/s.exec(html), cfg = JSON.parse(m[1]), exe = cfg.executable;
  const hash = sha(Buffer.concat(own.map((x) => fs.readFileSync(D('room', exe + x))))).slice(0, 12), shared = ARCADE && fs.existsSync(path.join(ARCADE, 'engine', hash, 'godot.wasm')), base = `${shared ? '../arcade' : '..'}/engine/${hash}/godot`;
  // The arcade's games use the same engine: point at their copy, so it's downloaded once for the mall and every game.
  if (!shared) fs.mkdirSync(D('engine', hash), { recursive: true }); for (const x of own) shared ? fs.rmSync(D('room', exe + x)) : fs.renameSync(D('room', exe + x), D('engine', hash, 'godot' + x));
  if (!shared) console.log('  note: the arcade isn\'t here or uses another engine, so the mall carries its own copy');
  cfg.fileSizes = Object.fromEntries(Object.entries(cfg.fileSizes).map(([k, v]) => [k === exe + '.wasm' ? base + '.wasm' : k, v]));
  Object.assign(cfg, { executable: base, mainPack: exe + '.pck' });
  html = html.replace(m[0], () => `const GODOT_CONFIG = ${JSON.stringify(cfg)};`).replace(`src="${exe}.js"`, `src="${base}.js"`); fs.writeFileSync(page, html);
} else console.log('  note: room/build is missing, so only the plain menu is included (run tools/build-room.sh)');
fs.writeFileSync(D('mall.json'), JSON.stringify({ title: data.title, room, shops, empty, music: fs.existsSync(R('site/shared/mall-music.json')) ? json(R('site/shared/mall-music.json')) : null }));

const layout = json(R('layout.json')); fs.writeFileSync(D('layout.json'), JSON.stringify(layout)); if (room) for (const f of ['early.js', 'shaders.json']) if (fs.existsSync(R('tools', f))) fs.copyFileSync(R('tools', f), D('room', f));
fs.writeFileSync(D('floor.json'), JSON.stringify(floorPlan(layout, 3)));      // for the shared service

fs.mkdirSync(R('.cache'), { recursive: true });
await import('./public-rooms.mjs').then((m) => m.build({ R, D, shops, room, problems }));
// Exhibits aren't part of the site. If there are any on this computer, they are made ready beside it.
if (LOCAL) { const x = await (await import('./exhibits.mjs')).ready(); problems.push(...x.problems); if (x.list.length) console.log(`  exhibits, only here: ${x.list.join(', ')}`); }
if (problems.length) { console.error('Problems in public/:\n' + problems.map((p) => '  - ' + p).join('\n')); process.exit(1); }

for (const f of walk(D())) if (!FAST && /\.(wasm|js|html|css|json|pck|svg|glb|horse)$/.test(f)) {
  const raw = fs.readFileSync(f); if (raw.length < 900) continue;
  for (const [ext, dir, fn] of [['.br', 'br', () => zlib.brotliCompressSync(raw, { params: { [zlib.constants.BROTLI_PARAM_LGWIN]: 24, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: raw.length, ...(f.endsWith('.horse') ? { [zlib.constants.BROTLI_PARAM_QUALITY]: 9 } : {}) } })], ['.gz', 'gz', () => zlib.gzipSync(raw, { level: 9 })]]) {
    const c = R('.cache', dir, sha(raw)); fs.mkdirSync(path.dirname(c), { recursive: true }); if (!fs.existsSync(c)) fs.writeFileSync(c, fn());
    if (fs.statSync(c).size < raw.length * 0.95) fs.copyFileSync(c, f + ext);
  }
}
// Caddy's ETag comes from size and time. A time made from the contents keeps it the same until the file changes.
for (const f of walk(D())) { const t = 1500000000 + parseInt(sha(fs.readFileSync(f)).slice(0, 7), 16); fs.utimesSync(f, t, t); }
console.log(`Built dist/: ${shops.length} shops, ${empty} empty units${Object.keys(local).length ? `, local overrides for ${Object.keys(local).join(', ')}` : ''}`);
if (!ARCADE) console.log('  note: no arcade site found (--arcade <folder>); its shops will stay shut');
