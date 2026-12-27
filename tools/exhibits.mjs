#!/usr/bin/env node
// Makes exhibits ready for the mall's server.
//   node tools/exhibits.mjs [from] [to]      (normally exhibits/ and dist-exhibits/; neither is ever committed)
// An exhibit is other people's work, so it isn't part of this repo or of the image. It is a folder the server gets
// separately: see docs/PUBLIC-ROOMS.md. ORIGINALS=<folder> also makes the pictures from the files named "original".
import fs from 'node:fs'; import path from 'node:path'; import { pathToFileURL } from 'node:url';
import { ID, json, webp, need } from './public-rooms.mjs';
const ROOT = path.resolve(import.meta.dirname, '..');

export async function ready(from = path.join(ROOT, 'exhibits'), to = path.join(ROOT, 'dist-exhibits')) {
  const problems = [], list = []; fs.rmSync(to, { recursive: true, force: true }); if (!fs.existsSync(from)) return { problems, list };
  for (const id of fs.readdirSync(from).sort()) {
    const dir = path.join(from, id), bad = (m) => problems.push(`exhibit ${id}: ${m}`); if (!fs.existsSync(path.join(dir, 'exhibit.json'))) continue;
    if (!ID.test(id)) { bad('the folder’s name may only have small letters, digits and dashes'); continue; } const x = json(path.join(dir, 'exhibit.json')), seen = new Set(); need(`exhibit ${id}`, x, ['title', 'artist', 'credit', 'source', 'source_label', 'text'], problems); fs.mkdirSync(path.join(to, id), { recursive: true });
    if (process.env.ORIGINALS) { const { picture } = await import('./web-picture.mjs'); for (const p of x.pictures) if (p.original && !fs.existsSync(path.join(dir, p.id + '.webp'))) await picture(fs.readFileSync(path.join(process.env.ORIGINALS, p.original)), dir, p.id); }
    x.pictures = x.pictures.map(({ original, ...p }) => {
      if (!ID.test(p.id ?? '') || seen.has(p.id)) bad(`"${p.id}" isn't a usable picture id, or it's there twice`); seen.add(p.id); let size = null;
      for (const f of [p.id + '.webp', p.id + '-small.webp']) { const file = path.join(dir, f), w = fs.existsSync(file) ? webp(file) : null; if (!w) { bad(`${f} is missing or isn't a WebP`); continue; } if (w.hidden.length) bad(`${f} still has hidden data (${w.hidden.join(', ').trim()})`); size ??= w; fs.copyFileSync(file, path.join(to, id, f)); }
      return { ...p, width: size?.width ?? 4, height: size?.height ?? 3 };
    });
    fs.writeFileSync(path.join(to, id, 'exhibit.json'), JSON.stringify(x)); list.push(id);
  }
  if (list.length) fs.writeFileSync(path.join(to, 'list.json'), JSON.stringify(list)); return { problems, list };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const { problems, list } = await ready(...process.argv.slice(2, 4).map((p) => path.resolve(p))); if (problems.length) { console.error(problems.join('\n')); process.exit(1); }
  console.log(list.length ? `ready: ${list.join(', ')}` : 'no exhibits here');
}
