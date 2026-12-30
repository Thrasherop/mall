// The Stables: the attempts of different AI models at one card horse, and the collection. Called by public-rooms.mjs.
// An attempt is a folder in public/horses/attempts with an attempt.json, its models (.glb) and a picture of each (.webp).
// A horse stands on its pedestal as soon as an attempt has it with the verdict "approved". How to add either: docs/HORSES.md.
import fs from 'node:fs'; import path from 'node:path';
const json = (f) => JSON.parse(fs.readFileSync(f, 'utf8')), BIG = 6e6;
// Nothing here may say where things lie on somebody's computer or in somebody's cloud.
const PRIVATE = /[A-Za-z]:[\\/]|\/(?:home|Users)\/|docs\.google|drive\.google|photos\.app|[\w.+-]+@[\w-]+\.\w/i;
const day = (d) => { const m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(d ?? ''); return m ? `${['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][m[2] - 1]} ${+m[3]}, ${m[1]}` : null; };

export function horses({ P, D, need, problems, room_ }) {
  const at = P('horses/attempts'), attempts = [], stations = {}, list = json(P('horses/collection.json')), names = list.horses.map((h) => h.name);
  if (new Set(names).size !== names.length) problems.push('horses/collection.json: a name is there twice'); if (list.centre && !names.includes(list.centre)) problems.push(`horses/collection.json: "centre" is "${list.centre}", which isn't in the list`);
  for (const h of list.horses) need(`horses/collection.json: ${h.name}`, h, ['name', 'kind', 'coat']);
  fs.mkdirSync(D('horses/attempts'), { recursive: true });
  for (const id of fs.readdirSync(at).sort()) {
    const dir = path.join(at, id), file = path.join(dir, 'attempt.json'), where = `horses/attempts/${id}`, bad = (t) => problems.push(`${where}: ${t}`); if (!fs.statSync(dir).isDirectory()) continue;
    if (!/^[a-z0-9][a-z0-9.-]*$/.test(id)) { bad('a folder name may only have small letters, digits, dots and dashes'); continue; } if (!fs.existsSync(file)) { bad('attempt.json is missing'); continue; }
    const raw = fs.readFileSync(file, 'utf8'); if (PRIVATE.test(raw)) bad(`attempt.json names a private place: ${PRIVATE.exec(raw)[0]}`); const a = JSON.parse(raw); need(where, a, ['model', 'started', 'task']); if (!a.horses?.length) { bad('it has no horses'); continue; }
    fs.mkdirSync(D('horses/attempts', id), { recursive: true });
    for (const h of a.horses) { if (!names.includes(h.name)) bad(`"${h.name}" isn't in collection.json`); if (!h.versions?.length) bad(`${h.name} has no versions`); const last = h.versions?.find((v) => v.final) ?? h.versions?.at(-1);
      for (const v of h.versions ?? []) { const f = path.join(dir, v.file ?? '?'), pic = (v.file ?? '').replace(/\.glb$/, '.webp'); if (!/^[a-z0-9][a-z0-9.-]*\.glb$/.test(v.file ?? '') || !fs.existsSync(f)) { bad(`${v.file} is missing`); continue; } if (fs.statSync(f).size > BIG) bad(`${v.file} is over ${BIG / 1e6} MB: make a lighter one`); if (!v.label) bad(`${v.file} has no label`);
        fs.copyFileSync(f, D('horses/attempts', id, v.file)); const has = fs.existsSync(path.join(dir, pic)); if (has) fs.copyFileSync(path.join(dir, pic), D('horses/attempts', id, pic)); else bad(`${pic} is missing`); v.picture = has ? `attempts/${id}/${pic}` : null;
        const facts = [['Made by', a.model], ['Reasoning level', a.level && (a.level_source ? `${a.level} (${a.level_source})` : a.level)], ['Made with', a.where], ['Worked on', [...new Set([day(a.started), day(a.ended)].filter(Boolean))].join(' to ')], ['This version', v.label + (day(v.done) ? `, ${day(v.done)}` : '')], ['Round', v.round && `${v.round}${v.round < (last?.round ?? 0) ? `. The last one was ${last.round}` : ''}`], ['Verdict', h.verdict]].filter(([, x]) => x).map(([k, x]) => [k, String(x)]);
        stations[`horse:${id}/${v.file}`] = { id: `horse:${id}/${v.file}`, title: h.name, about: { title: h.name, sub: a.model, picture: v.picture, wide: true, text: v.label, notes: [`The job: ${a.task}`, ...(a.feedback ?? []).map((t) => `What the owner said along the way: “${t}”`), ...(a.notes ?? [])], facts, links: [] } }; }
      // the finished ones; with several, the latest
      const c = list.horses.find((x) => x.name === h.name); if (h.verdict === 'approved' && last && c && (!c.model || (last.done ?? '') > (c.done ?? ''))) Object.assign(c, { model: `${id}/${last.file}`, by: a.model + (a.level ? ` (${a.level})` : ''), done: last.done }); }
    if (a.benchmark !== false) attempts.push({ id, model: a.model, level: a.level ?? '', started: a.started, horses: a.horses });      // "benchmark": false keeps a folder for the pedestals only
  }
  attempts.sort((a, b) => a.started < b.started ? -1 : 1); for (const h of list.horses) if (h.model) { const s = stations['horse:' + h.model]; stations['stand:' + h.name] = { ...s, id: 'stand:' + h.name, about: { ...s.about, text: `${h.kind}. ${h.coat}.` } }; }
  room_('horses', { title: 'The Stables', attempts, horses: list.horses, centre: list.centre ?? '' }, stations); console.log(`  horses: ${attempts.length} attempts, ${list.horses.filter((h) => h.model).length} of ${names.length} finished`);
}
