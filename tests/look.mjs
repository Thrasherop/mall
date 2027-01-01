// Pictures at eye height. node tests/look.mjs [floors] [only these names…]
import fs from 'node:fs'; import path from 'node:path'; import { start, here, sleep } from './browser.mjs';
const standard = String(JSON.parse(fs.readFileSync(path.join(here, '..', 'layout.json'))).settings.floors), floors = process.argv[2] ?? standard, only = process.argv.slice(3), t = await start(), p = await t.open(`?floors=${floors}`), dir = path.join(here, 'shots', floors === standard ? '' : `${floors}-floors`); fs.mkdirSync(dir, { recursive: true });
const E = 1.62, V = JSON.parse(fs.readFileSync(path.join(here, 'views.json'))); console.log('loaded in', p.took, 's'); await t.rooms(p); await t.ask(p, 'sharp', 1); if (process.env.HOUR) { await t.ask(p, 'hour', process.env.HOUR); await sleep(1500); }
for (const [n, x, y, z, yaw, pitch] of V) { if (only.length && !only.includes(n)) continue; if (y / 6 >= floors) continue; await t.eye(p, x, y + E, z, yaw, pitch, path.join(dir, n + (process.env.HOUR ? '-' + process.env.HOUR : '') + '.png')); }
console.log(t.errors.length ? t.errors : 'no errors'); await t.stop();
