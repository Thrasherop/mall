// The public library, the public gallery and its exhibits: checks public/ and puts it into the site. Called by build.mjs.
// It stops the build when anything lacks a source, a licence or its files, or when a picture still carries hidden data.
import fs from 'node:fs'; import path from 'node:path';
const json = (f) => JSON.parse(fs.readFileSync(f, 'utf8')), ID = /^[a-z0-9][a-z0-9-]*$/;

// Reads a WebP's size, and which extra parts it has.
function webp(f) {
  const b = fs.readFileSync(f), parts = []; if (b.toString('latin1', 0, 4) !== 'RIFF' || b.toString('latin1', 8, 12) !== 'WEBP') return null; let width = 0, height = 0;
  for (let p = 12; p + 8 <= b.length;) { const k = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4), d = p + 8; parts.push(k); if (k === 'VP8X') { width = 1 + b.readUIntLE(d + 4, 3); height = 1 + b.readUIntLE(d + 7, 3); } else if (k === 'VP8 ' && !width) { width = b.readUInt16LE(d + 6) & 0x3fff; height = b.readUInt16LE(d + 8) & 0x3fff; } else if (k === 'VP8L' && !width) { const v = b.readUInt32LE(d + 1); width = 1 + (v & 0x3fff); height = 1 + ((v >> 14) & 0x3fff); } p = d + n + (n & 1); }
  return { width, height, hidden: parts.filter((k) => k === 'EXIF' || k === 'XMP ') };
}

export function build({ R, D, shops, room, problems }) {
  const P = (...p) => R('public', ...p), kit = fs.readFileSync(R('site/kit/VERSION'), 'utf8').trim(), members = (id) => shops.find((s) => s.room === id)?.members ?? null;
  const need = (where, x, fields) => { for (const k of fields) if (typeof x[k] !== 'string' || !x[k].trim()) problems.push(`${where}: "${k}" is missing`); if (x.source && !/^https:\/\//.test(x.source)) problems.push(`${where}: "source" must be a full https address`); };
  const picture = (where, dir, id) => { let size = null; for (const f of [id + '.webp', id + '-small.webp']) { const file = path.join(dir, f), w = fs.existsSync(file) ? webp(file) : null; if (!w) { problems.push(`${where}: ${f} is missing or isn't a WebP (run tools/fetch-public.mjs)`); continue; } if (w.hidden.length) problems.push(`${where}: ${f} still has hidden data (${w.hidden.join(', ').trim()})`); size ??= w; } return size ?? { width: 4, height: 3 }; };
  const unique = (where, list) => { const seen = new Set(); for (const x of list) { if (!ID.test(x.id ?? '')) problems.push(`${where}: "${x.id}" isn't a usable id`); if (seen.has(x.id)) problems.push(`${where}: "${x.id}" is there twice`); seen.add(x.id); } };
  const room_ = (id, data, stations) => { fs.writeFileSync(D(id, 'catalog.json'), JSON.stringify(data)); fs.writeFileSync(D(id, 'stations.json'), JSON.stringify(stations)); if (!room) return; const pack = R('room/build', id + '.pck'); if (!fs.existsSync(pack)) { problems.push(`room/build/${id}.pck is missing (run tools/build-room.sh)`); return; }
    fs.copyFileSync(pack, D(id, id + '.pck')); fs.rmSync(D('room', id + '.pck'), { force: true }); fs.writeFileSync(D(id, 'room.json'), JSON.stringify({ kit, godot: '4.7.2', own: true, pack: id + '.pck', packBytes: fs.statSync(pack).size, script: `res://${id}/${id}.gd`, data: 'catalog.json', stations: 'stations.json' })); };

  // ---- books
  const lib = json(P('library.json')); unique('library.json', lib.books); const st = {};
  for (const b of lib.books) {
    need(`library.json: ${b.id}`, b, ['title', 'author', 'year', 'shelf', 'about', 'licence', 'source']); const dir = P('library', b.id); if (!fs.existsSync(path.join(dir, 'index.html'))) { problems.push(`library.json: ${b.id}: the book isn't here (run tools/fetch-public.mjs)`); continue; }
    const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8'); if (/<script(?![^>]*src="\.\.\/\.\.\/read\/read\.js")/i.test(html)) problems.push(`library.json: ${b.id}: the book has a script of its own`); if (!/Project Gutenberg/.test(html)) problems.push(`library.json: ${b.id}: Project Gutenberg's licence text is gone`);
    fs.cpSync(dir, D('library', b.id), { recursive: true });
    st['book:' + b.id] = { id: 'book:' + b.id, title: b.title, url: b.id + '/', about: { title: b.title, sub: `${b.author}, ${b.year}`, text: b.about, facts: [['Shelf', b.shelf], ['Licence', b.licence]], links: [{ label: 'Project Gutenberg’s page', url: b.source }] } };
  }
  room_('library', { title: lib.title, members: members('library'), books: lib.books.map(({ gutenberg, source, ...b }) => b) }, st);

  // ---- pictures
  const gal = json(P('gallery.json')); unique('gallery.json', gal.pictures); const sg = {}; fs.mkdirSync(D('gallery', 'pictures'), { recursive: true });
  const pictures = gal.pictures.map(({ commons, ...p }) => {
    need(`gallery.json: ${p.id}`, p, ['room', 'title', 'artist', 'year', 'about', 'licence', 'source']); const size = picture(`gallery.json: ${p.id}`, P('gallery'), p.id); for (const f of [p.id + '.webp', p.id + '-small.webp']) if (fs.existsSync(P('gallery', f))) fs.copyFileSync(P('gallery', f), D('gallery', 'pictures', f));
    sg['pic:' + p.id] = { id: 'pic:' + p.id, title: p.title, about: { title: p.title, sub: `${p.artist}, ${p.year}`, picture: `pictures/${p.id}.webp`, wide: true, text: p.about, facts: [['Licence', p.licence]], links: [{ label: 'Source: Wikimedia Commons', url: p.source }] } };
    return { ...p, width: size.width, height: size.height };
  });

  // ---- exhibits: kept apart from the site, because the server decides each time whether to hand them out
  const X = (...p) => R('dist-exhibits', ...p); fs.rmSync(X(), { recursive: true, force: true }); fs.mkdirSync(X(), { recursive: true });
  for (const id of gal.exhibits) {
    const dir = P('exhibits', id); if (!ID.test(id) || !fs.existsSync(path.join(dir, 'exhibit.json'))) { problems.push(`gallery.json: there is no exhibit "${id}" in public/exhibits`); continue; }
    const x = json(path.join(dir, 'exhibit.json')); need(`exhibit ${id}`, x, ['title', 'artist', 'credit', 'source', 'source_label', 'text']); unique(`exhibit ${id}`, x.pictures); fs.mkdirSync(X(id));
    x.pictures = x.pictures.map(({ original, ...p }) => { const s = picture(`exhibit ${id}: ${p.id}`, dir, p.id); for (const f of [p.id + '.webp', p.id + '-small.webp']) if (fs.existsSync(path.join(dir, f))) fs.copyFileSync(path.join(dir, f), X(id, f)); return { ...p, width: s.width, height: s.height }; });
    fs.writeFileSync(X(id, 'exhibit.json'), JSON.stringify(x));
  }
  room_('gallery', { title: gal.title, members: members('gallery'), pictures, exhibits: gal.exhibits }, sg);
  // ---- the worlds shop has no files of its own here: its list comes from the worlds service while people walk
  if (shops.some((s) => s.room === 'worlds')) room_('worlds', { title: shops.find((s) => s.room === 'worlds').name }, {});
  console.log(`  public rooms: ${lib.books.length} books, ${pictures.length} pictures, ${gal.exhibits.length} exhibit${gal.exhibits.length === 1 ? '' : 's'}`);
}
