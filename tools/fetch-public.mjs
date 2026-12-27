#!/usr/bin/env node
// Fetches the books and pictures named in public/library.json and public/gallery.json that aren't here yet.
//   npm install && node tools/fetch-public.mjs [id ...]      an id fetches that one again
// Pictures are made web-sized and lose all their hidden data (camera, place, comments). Books keep Project Gutenberg's own
// text, including its licence, and lose scripts and links to other sites' files.
// Slow on purpose: Wikimedia Commons asks for few requests. Run it by hand; the build only uses what is already here.
import fs from 'node:fs'; import path from 'node:path'; import zlib from 'node:zlib'; import sharp from 'sharp';
const ROOT = path.resolve(import.meta.dirname, '..'), P = (...p) => path.join(ROOT, 'public', ...p), json = (f) => JSON.parse(fs.readFileSync(f, 'utf8'));
const again = process.argv.slice(2), sleep = (ms) => new Promise((r) => setTimeout(r, ms)), UA = { 'User-Agent': 'MallCuration/1.0 (personal, non-commercial)' }; let last = 0;
async function get(url) { for (let k = 0; k < 4; k++) { await sleep(Math.max(0, last + 9000 - Date.now())); last = Date.now(); const r = await fetch(url, { headers: UA }); if (r.ok) return r; if (r.status === 404) throw new Error(`not there: ${url}`); console.log(`  ${r.status}, waiting`); await sleep(60000 * (k + 1)); } throw new Error(`gave up on ${url}`); }

const BIG = 1920, SMALL = 640;
async function picture(buf, to, id) {
  fs.mkdirSync(to, { recursive: true });       // sharp leaves out all metadata unless asked to keep it
  const img = sharp(buf, { limitInputPixels: false }).rotate(), big = await img.clone().resize(BIG, BIG, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 82 }).toFile(path.join(to, id + '.webp')); await img.clone().resize(SMALL, SMALL, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 80 }).toFile(path.join(to, id + '-small.webp')); return { width: big.width, height: big.height };
}

function unzip(b) { // enough for Project Gutenberg's archives
  let e = b.length - 22; while (b.readUInt32LE(e) !== 0x06054b50) e--; const out = {}; let p = b.readUInt32LE(e + 16);
  for (let i = b.readUInt16LE(e + 10); i--;) { const how = b.readUInt16LE(p + 10), size = b.readUInt32LE(p + 20), n = b.readUInt16LE(p + 28), name = b.toString('utf8', p + 46, p + 46 + n), at = b.readUInt32LE(p + 42), from = at + 30 + b.readUInt16LE(at + 26) + b.readUInt16LE(at + 28); const raw = b.subarray(from, from + size); out[name] = how ? zlib.inflateRawSync(raw) : raw; p += 46 + n + b.readUInt16LE(p + 30) + b.readUInt16LE(p + 32); }
  return out;
}
async function book(b) {
  const files = unzip(Buffer.from(await (await get(`https://www.gutenberg.org/cache/epub/${b.gutenberg}/pg${b.gutenberg}-h.zip`)).arrayBuffer())), to = P('library', b.id); fs.rmSync(to, { recursive: true, force: true }); fs.mkdirSync(to, { recursive: true });
  const page = Object.keys(files).find((f) => /\.html?$/.test(f)); let html = files[page].toString('utf8');
  html = html.replace(/<script[\s\S]*?<\/script>/gi, '').replace(/<link\b[^>]*>/gi, '').replace(/\son\w+="[^"]*"/gi, '').replace(/<meta\b[^>]*http-equiv="(?!content-type)[^>]*>/gi, '');
  for (const f of Object.keys(files)) { if (!/\.(jpe?g|png|gif)$/i.test(f)) continue; const name = path.basename(f).replace(/\.\w+$/, '').replace(/[^\w-]/g, '_') + '.webp', used = html.includes(path.basename(f)); if (!used) continue; await sharp(files[f], { limitInputPixels: false }).resize(900, 1100, { fit: 'inside', withoutEnlargement: true }).webp({ quality: 72 }).toFile(path.join(to, name)); html = html.replaceAll(new RegExp(`(["'])[^"']*${path.basename(f).replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\1`, 'g'), `"${name}"`); }
  html = html.replace(/<img(?![^>]*loading=)/gi, '<img loading="lazy"').replace(/<head[^>]*>/i, (h) => `${h}\n<link rel="stylesheet" href="../../read/read.css"><script src="../../read/read.js" defer></script>`);
  fs.writeFileSync(path.join(to, 'index.html'), html);
}

for (const b of json(P('library.json')).books) if (again.includes(b.id) || !fs.existsSync(P('library', b.id, 'index.html'))) try { await book(b); console.log('book    ', b.id); } catch (e) { console.log('FAILED   ', b.id, e.message); }
const list = json(P('gallery.json')), todo = list.pictures.filter((p) => again.includes(p.id) || !fs.existsSync(P('gallery', p.id + '.webp')));
if (todo.length) {
  const api = `https://commons.wikimedia.org/w/api.php?${new URLSearchParams({ action: 'query', format: 'json', prop: 'imageinfo', iiprop: 'url|size|extmetadata', iiextmetadatafilter: 'LicenseShortName|Artist', iiurlwidth: BIG, titles: todo.map((p) => p.commons).join('|') })}`, d = (await (await get(api)).json()).query, same = Object.fromEntries((d.normalized ?? []).map((n) => [n.to, n.from])), info = {};
  for (const x of Object.values(d.pages)) info[same[x.title] ?? x.title] = x.imageinfo?.[0];
  for (const p of todo) { const i = info[p.commons]; if (!i) { console.log('NOT FOUND', p.commons); continue; } const licence = i.extmetadata.LicenseShortName?.value; if (!/^(public domain|cc0|cc by)/i.test(licence ?? '')) { console.log('LICENCE?  ', p.id, licence); continue; }
    const s = await picture(Buffer.from(await (await get(i.thumburl ?? i.url)).arrayBuffer()), P('gallery'), p.id); console.log('picture ', p.id, `${s.width}x${s.height}`, licence); }
}
// An exhibit's own pictures: local originals named in its list, made web-sized the same way.
for (const id of list.exhibits) { const dir = P('exhibits', id), x = json(path.join(dir, 'exhibit.json')), from = process.env.ORIGINALS; for (const p of x.pictures) if (from && p.original && (again.includes(id) || !fs.existsSync(path.join(dir, p.id + '.webp')))) { const s = await picture(fs.readFileSync(path.join(from, p.original)), dir, p.id); console.log('exhibit ', id, p.id, `${s.width}x${s.height}`); } }
