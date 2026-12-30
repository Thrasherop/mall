/* What someone writes about the horses. It is always kept in this browser. Someone who came with a private review link
 * (/horses/#review=<key>) also has it saved in the mall as they type, and finds it on every device where they open their link.
 *   HorseNotes.entry(name, round)  .write(name, round, { verdict, note })  .state(name, round)  .settle(name, round, mine)  .onChange(f)
 * Nothing is ever replaced unseen: the mall says which version is its newest, and if someone wrote on two devices, both are shown.
 * The mall may not answer at all: then notes wait here, and go out as soon as it does. */
window.HorseNotes = (() => {
  const KEY = 'stables:notes', SYNC = 'stables:saved', WHO = 'stables:reviewer', ASIDE = 'stables:aside:', AT = new URL('../db/horse-notes', location.href).href, NONE = { verdict: null, note: '' };
  const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
  /* A browser may refuse to keep things. Then they live as long as the page. */
  const mem = {}, get = (k) => { if (k in mem) return structuredClone(mem[k]); try { const v = JSON.parse(localStorage.getItem(k) ?? '{}'); return v && typeof v === 'object' ? v : {}; } catch { return {}; } };
  const set = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); delete mem[k]; } catch { mem[k] = structuredClone(v); } };
  const heard = new Set(), changed = () => { for (const f of [...heard]) f(); }; window.addEventListener('storage', (e) => { if ([KEY, SYNC, WHO].includes(e.key)) changed(); });      // also from another tab

  /* ---- here: { "Sophia": [{ round, verdict, note, date }] }. A note belongs to the round it was written on. */
  const entry = (name, round) => (get(KEY)[name] ?? []).find((n) => n.round === round) ?? null, before = (name, round) => (get(KEY)[name] ?? []).filter((n) => n.round < round).sort((a, b) => b.round - a.round), same = (a, b) => (a?.verdict ?? null) === (b?.verdict ?? null) && (a?.note ?? '') === (b?.note ?? '');
  const lay = (name, round, v, date) => { const all = get(KEY), l = (all[name] ?? []).filter((n) => n.round !== round); if (v.verdict || v.note) l.push({ round, verdict: v.verdict ?? null, note: v.note, date }); if (l.length) all[name] = l.sort((a, b) => a.round - b.round); else delete all[name]; set(KEY, all); };
  const write = (name, round, v) => { const n = { verdict: v.verdict ?? null, note: v.note.trim() }; if (same(entry(name, round), n)) return; lay(name, round, n, today()); navigator.storage?.persist?.().catch(() => {}); changed(); soon(700); };
  const list = () => Object.entries(get(KEY)).flatMap(([horse, l]) => l.map((n) => ({ horse, round: n.round, verdict: n.verdict ?? null, note: n.note, date: n.date }))).sort((a, b) => a.horse.localeCompare(b.horse) || a.round - b.round);

  /* ---- in the mall. For each note that was ever saved: { rev, verdict, note } as the mall has it, `sent`: what is or was on its way, and
   * `other`: a newer version from another device that isn't settled yet. */
  const id = (name, round) => `${name}|${round}`, parts = (k) => { const i = k.lastIndexOf('|'); return [k.slice(0, i), +k.slice(i + 1)]; }, saved = (k) => get(SYNC)[k] ?? null, mark = (k, v) => { const s = get(SYNC); if (v) s[k] = v; else delete s[k]; set(SYNC, s); }, here = (k) => entry(...parts(k)) ?? NONE, open = (k) => !same(here(k), saved(k) ?? NONE);
  const waiting = () => [...new Set([...list().map((n) => id(n.horse, n.round)), ...Object.keys(get(SYNC))])].filter((k) => open(k) && !saved(k)?.other), who = () => get(WHO), linked = () => !!who().key && !who().dead;
  let busy = false, again = false, timer = 0, delay = 5000, trouble = false, leaving = new Set();
  const soon = (ms) => { if (!linked()) return; clearTimeout(timer); timer = setTimeout(run, ms); };
  const ask = async (body) => {
    const key = who().key, r = await fetch(AT, { cache: 'no-store', headers: { Authorization: `Bearer ${key}`, ...(body ? { 'Content-Type': 'application/json' } : {}) }, ...(body ? { method: 'POST', body: JSON.stringify(body), keepalive: true } : {}), signal: AbortSignal.timeout(20000) }), v = await r.json();
    if (r.status === 401) { if (who().key === key) set(WHO, { ...who(), dead: true }); throw new Error('the link is dead'); } if (v.off || ![200, 409, 400].includes(r.status)) throw new Error(v.message ?? 'the mall keeps no notes right now'); return { ...v, status: r.status };
  };
  const post = (k) => { const [horse, round] = parts(k), n = entry(horse, round) ?? NONE, s = saved(k), v = { horse, round, verdict: n.verdict ?? null, note: n.note, date: n.date ?? today(), base: s?.rev ?? 0 }; mark(k, { ...(s ?? { rev: 0, ...NONE }), sent: [...(s?.sent ?? []), { verdict: v.verdict, note: v.note }].slice(-4) }); return v; };
  const clean = (n) => ({ rev: n.rev, verdict: n.verdict ?? null, note: n.note });
  /** The mall has another version than the one we knew. Whose is it, and does it matter? */
  const meet = (k, n) => {
    const s = saved(k), mine = here(k); if (n.rev === s?.rev && !s.other) return;
    if (same(mine, n)) mark(k, clean(n));                                                     // the same words
    else if (!open(k) && !(s && n.rev < s.rev)) { mark(k, clean(n)); lay(...parts(k), clean(n), n.date); }      // nothing new here: take it
    else if (!n.rev || (s && n.rev < s.rev) || s?.sent?.some((x) => same(x, n)) || (!s && same(n, NONE))) mark(k, clean(n));      // our own from a moment ago, or an older copy was put back there: ours goes out again
    else mark(k, { ...(s ?? { rev: 0, ...NONE }), other: { ...clean(n), date: n.date } });          // written on two devices: the reader decides
  };
  async function fetchAll() {
    const v = await ask(), w = who(); if (v.person !== w.person) {      // someone else's link in this browser: their notes, not ours
      if (w.person) { set(ASIDE + w.person, { notes: get(KEY), saved: get(SYNC) }); const a = get(ASIDE + v.person); set(KEY, a.notes ?? {}); set(SYNC, a.saved ?? {}); } set(WHO, { ...w, person: v.person });
    }
    const has = new Set(v.notes.map((n) => id(n.horse, n.round))); for (const k of Object.keys(get(SYNC))) if (!has.has(k)) mark(k, null); for (const n of v.notes) meet(id(n.horse, n.round), n);
  }
  const refused = new Set();      // a note the mall can't keep doesn't hold up the others
  async function send() { refused.clear(); for (let i = 0; i < 400; i++) { const k = waiting().find((x) => !refused.has(x)); if (!k) { if (refused.size) throw new Error('not all were taken'); return; } const v = post(k), r = await ask(v); if (r.status === 200) mark(k, { rev: r.rev, verdict: v.verdict, note: v.note }); else if (r.code === 'newer') meet(k, r.now); else refused.add(k); changed(); } }
  async function run() {
    clearTimeout(timer); if (!linked()) return; if (busy) { again = true; return; } busy = true; again = false; changed(); const all = async () => { await fetchAll(); changed(); await send(); };
    try { await (navigator.locks ? navigator.locks.request('stables', all) : all()); trouble = false; delay = 5000; } catch { trouble = true; }      // one tab at a time
    busy = false; changed(); if (!linked()) return; if (trouble) { timer = setTimeout(run, delay); delay = Math.min(delay * 2, 60000); } else timer = setTimeout(run, again ? 50 : 60000);
  }
  /* The page goes away: what was typed a moment ago is sent along. The answer is never heard; the next visit finds out. */
  const go = () => { for (const f of leaving) f(); if (linked()) for (const k of waiting().slice(0, 5)) ask(post(k)).catch(() => {}); }; window.addEventListener('pagehide', go); document.addEventListener('visibilitychange', () => { if (document.hidden) go(); else soon(0); }); window.addEventListener('online', () => soon(0));

  /** The private link: the part after # never leaves the browser, and doesn't stay in the address. */
  let half = false; const arrive = () => { const m = /[#&]review=([^&]*)/.exec(location.hash); if (!m) return; history.replaceState(null, '', location.pathname + location.search); if (!/^[\w-]{43}$/.test(m[1])) { half = true; changed(); return; } half = false; const w = who(); set(WHO, w.key === m[1] ? { ...w, dead: undefined } : { key: m[1], person: w.person }); changed(); run(); };
  window.addEventListener('hashchange', arrive); arrive(); if (!busy) soon(0);
  return { entry, before, write, list, today, waiting, clear() { set(KEY, {}); changed(); }, onChange(f) { heard.add(f); return () => heard.delete(f); }, onLeave(f) { leaving.add(f); return () => leaving.delete(f); },
    get kept() { return !(KEY in mem); }, get person() { return linked() ? who().person ?? '' : null; }, get dead() { return !!who().dead; }, get half() { return half; },
    clashes: () => Object.entries(get(SYNC)).filter(([, s]) => s.other).map(([k, s]) => ({ horse: parts(k)[0], round: parts(k)[1], other: s.other })), clash: (name, round) => linked() ? saved(id(name, round))?.other ?? null : null,
    /** none: nothing written; here: only in this browser; saved, saving, waiting: with a link; clash: see `clash`. */
    state(name, round) { const k = id(name, round); if (!linked()) return entry(name, round) ? 'here' : 'none'; if (saved(k)?.other) return 'clash'; return open(k) ? (trouble ? 'waiting' : 'saving') : entry(name, round) || saved(k) ? 'saved' : 'none'; },
    settle(name, round, mine) { const k = id(name, round), o = saved(k)?.other; if (!o) return; mark(k, clean(o)); if (!mine) lay(name, round, clean(o), o.date); changed(); soon(0); },
  };
})();
