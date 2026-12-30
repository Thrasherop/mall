/* What visitors share: the tables of high scores, and things put down on the floor for others to find. A small service behind /shared/ keeps
 * them. It may be missing or down: then nothing of this is offered, and the mall is as it always was.
 *   Together.start(room, base)
 * Games know nothing of it: they keep their own best score in this browser, and arcade/scores.json says where. */
window.Together = (() => {
  const h = RoomKit.h, get = (k, d) => { try { return JSON.parse(localStorage.getItem('together:' + k)) ?? d; } catch { return d; } }, set = (k, v) => { try { localStorage.setItem('together:' + k, JSON.stringify(v)); } catch {} };
  const num = (n) => Number(n).toLocaleString('en-US'), wait = (ms) => new Promise((r) => setTimeout(r, ms));
  let room, base, now = null, games = {}, seen = 0, misses = 0, timer = 0, turn = 0, facts = {};      // now: what the service said last, or null while it isn't there

  const show = () => {
    room.kit.lacks?.[now?.floor ? 'delete' : 'add']('drop');
    room.onFloor?.(JSON.stringify({ on: !!now?.floor, items: now?.floor ? now.items : [] })); room.onScores?.(JSON.stringify(now?.scores ?? {}));
    // Also in the panel about a game.
    for (const id of Object.keys(games)) { const a = room.stations[id]?.about, l = now?.scores[id]; if (!a) continue; facts[id] ??= a.facts ?? []; a.facts = l?.length ? [['High scores', l.map((s, i) => `${i + 1}. ${s.name ? s.name + ' ' : ''}${num(s.score)}`).join(' · ')], ...facts[id]] : facts[id]; }
  };
  /* Asking also says that someone is here: the floor is swept when nobody has asked for five minutes. A hidden page doesn't ask. */
  const ask = async () => {
    clearTimeout(timer); if (document.hidden) return; const mine = ++turn; let v = null, busy = false;
    try { const r = await fetch(`${base}shared/state${now ? `?rev=${now.rev}` : ''}`, { cache: 'no-store', signal: AbortSignal.timeout(10000) }); busy = r.status === 429; if (r.ok) v = await r.json(); } catch {}
    if (mine !== turn) return;      // something was put down or picked up meanwhile: this answer is already old
    if (v && !v.off && v.rev !== undefined) { misses = 0; seen = 1; if (v.scores) { now = v; show(); } } else if (!busy && now && ++misses >= 3) { now = null; show(); }
    timer = setTimeout(ask, now ? (room.kit.running ? 20000 : 5000) : seen ? 30000 : 300000);
  };
  const send = async (what, v) => {
    turn++; clearTimeout(timer); let r = null; try { const a = await fetch(`${base}shared/${what}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(v), signal: AbortSignal.timeout(10000) }); r = await a.json(); r.ok = a.ok && !r.off; } catch { r = { ok: false }; }
    if (!r.ok) r.message ??= "That didn't work. Try again in a moment."; turn++; clearTimeout(timer); timer = setTimeout(ask, 400); return r;
  };

  /* ---- scores */
  const best = (id) => { const g = games[id]; let top = 0; for (const k of g?.file ? [`arcade:file:${id}`] : g?.storage ?? []) try { const v = JSON.parse(localStorage.getItem(k)), n = Math.floor(Number(g.field ? v?.[g.field] : v)); if (n > top && n <= g.max) top = n; } catch {} return top; };
  const fits = (id, n) => { const l = now?.scores[id]; return !!l && n > 0 && n <= games[id].max && n > (get('told', {})[id] ?? 0) && (l.length < 10 || n > l.at(-1).score); }, told = (id, n) => set('told', { ...get('told', {}), [id]: n });
  const table = (l, place) => h('table', { class: 'tg-table' }, h('tbody', {}, l.map((s, i) => h('tr', i + 1 === place ? { class: 'tg-mine' } : {}, h('td', {}, `${i + 1}.`), h('td', {}, s.name || s.date), h('td', {}, num(s.score))))));
  const offer = async (id, n) => {
    if (!fits(id, n)) return; for (let i = 0; i < 20 && !['look', 'free'].includes(room.kit.mode); i++) await wait(150);
    const g = games[id], rule = now?.name ?? { max: 0 }; if (!fits(id, n)) return; let done = false; const p = room.kit.panel(g.title, { closed: () => { if (!done) told(id, n); } }); if (!p) return;
    const say = h('p', { class: 'rk-dim', role: 'status' }, rule.max ? `${rule.hint}, like in an old arcade. Everyone who visits sees it.` : 'Everyone who visits sees it.');
    const field = rule.max ? h('input', { class: 'tg-name', 'aria-label': 'Your name on the table', maxlength: rule.max, size: rule.max + 1, autocomplete: 'off', autocapitalize: 'characters', spellcheck: 'false', autofocus: '', value: get('name', '') }) : null;
    const go = h('button', { type: 'button', class: 'rk-main', onclick: async () => {
      const name = field?.value.trim().toUpperCase() ?? ''; if (field && (name.length < rule.min || !new RegExp(`^[${rule.letters}]+$`).test(name))) { say.textContent = `${rule.hint}, please.`; field.focus(); return; }
      go.disabled = true; const r = await send('score', { game: id, score: n, name }); go.disabled = false; if (r.ok || r.code === 'low') { done = true; told(id, n); if (name) set('name', name); if (now && r.table) { now = { ...now, scores: { ...now.scores, [id]: r.table } }; show(); } }
      if (!p.open) return; if (!r.ok && r.code !== 'low') { say.textContent = r.message; field?.focus(); return; }
      p.fill(h('p', { class: 'rk-lead' }, r.ok ? `Place ${r.place}!` : r.message), table(r.table ?? [], r.place), h('div', { class: 'rk-row' }, h('button', { type: 'button', class: 'rk-main', autofocus: '', onclick: () => p.close() }, 'Back to the arcade'))); } }, 'Put it on the table');
    field?.addEventListener('keydown', (e) => { if (e.key === 'Enter') go.click(); });
    p.fill(h('p', { class: 'rk-lead' }, `Your best so far: ${num(n)}${g.unit ? ` ${g.unit}` : ''}. That's one of the ten best here.`), field, say, h('div', { class: 'rk-row' }, go, h('button', { type: 'button', onclick: () => p.close() }, 'Not now')));
  };

  return { best, get on() { return !!now; }, ask,
    async start(r, b) {
      room = r; base = b; try { const g = await fetch(b + 'arcade/scores.json'); if (g.ok) games = await g.json(); } catch {}
      room.floorDrop = async (n, v) => room.onFloorDone(n, JSON.stringify(await send('drop', JSON.parse(v)))); room.floorTake = async (n, id) => room.onFloorDone(n, JSON.stringify(await send('take', { id }))); room.scored = (id, n) => setTimeout(() => offer(id, n), 900);
      const leave = room.kit.leave; room.kit.leave = async () => { const id = room.kit.running && room.kit.station?.id; await leave(); if (id && games[id] && now) offer(id, best(id)); };
      document.addEventListener('visibilitychange', () => { if (!document.hidden) ask(); }); ask();
    } };
})();
