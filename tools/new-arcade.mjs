// Puts this mall's own arcade room (room/arcade, exported as room/build/arcade.pck) and the newer cabinets (arcade/<game>.glb) over the arcade's
// finished site. The games, their pages and everything said about them stay as they come. A game without a cabinet here keeps its own.
//   node tools/new-arcade.mjs <the arcade's finished site>      changes that folder; build-room.sh comes before, build.mjs after
import fs from 'node:fs'; import path from 'node:path'; import zlib from 'node:zlib'; const ROOT = path.resolve(import.meta.dirname, '..'), at = path.resolve(process.argv[2]), made = path.join(ROOT, 'room/build/arcade.pck');
const glb = (b) => { if (b.toString('latin1', 0, 4) !== 'glTF' || b.readUInt32LE(8) !== b.length) throw new Error('not a whole .glb'); return JSON.parse(b.subarray(20, 20 + b.readUInt32LE(12))).nodes.map((n) => n.name); };
// Browsers get the packed files where there were some.
const put = (f, b) => { const had = ['.br', '.gz'].filter((x) => fs.existsSync(f + x)); fs.writeFileSync(f, b); if (had.includes('.br')) fs.writeFileSync(f + '.br', zlib.brotliCompressSync(b, { params: { [zlib.constants.BROTLI_PARAM_SIZE_HINT]: b.length } })); if (had.includes('.gz')) fs.writeFileSync(f + '.gz', zlib.gzipSync(b, { level: 9 })); };
const info = JSON.parse(fs.readFileSync(path.join(at, 'room.json'), 'utf8')), kit = fs.readFileSync(path.join(ROOT, 'room/kit/VERSION'), 'utf8').trim(), old = []; let n = 0;
for (const id of fs.readdirSync(path.join(at, 'play'))) {
  const f = path.join(at, 'play', id, 'cabinet.glb'), own = path.join(ROOT, 'arcade', id + '.glb'); if (!fs.existsSync(f)) continue; if (!fs.existsSync(own)) { old.push(id); continue; }
  const b = fs.readFileSync(own), now = glb(b), gone = glb(fs.readFileSync(f)).filter((x) => /^(screen|title|title_back|maker)$/.test(x) && !now.includes(x)); if (gone.length) { console.error(`arcade/${id}.glb has no ${gone.join(', ')}`); process.exit(1); } put(f, b); n++;
}
// The hoops are this room's, so what their table counts is said here.
const scores = path.join(at, 'scores.json'); if (fs.existsSync(scores)) { const s = JSON.parse(fs.readFileSync(scores, 'utf8')); s.hoops = { title: 'Hoops', unit: 'baskets in 45 seconds', max: 60 }; put(scores, Buffer.from(JSON.stringify(s))); }
const pack = fs.readFileSync(made); put(path.join(at, info.pack), pack); put(path.join(at, 'room.json'), Buffer.from(JSON.stringify({ ...info, kit, packBytes: pack.length }))); fs.rmSync(made);      // build.mjs must not take it for a room of its own
console.log(`  arcade: the mall's own room, ${(pack.length / 1e6).toFixed(1)} MB, and ${n} newer cabinets${old.length ? `; as they came: ${old.join(', ')}` : ''}`);
