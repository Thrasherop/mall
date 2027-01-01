/* The locker shop's page side: the box for a code word, the management desk, and the line between the room (room/works/lockers.gd) and the
 * storage (lockers.js, unchanged). Start it once the room runs:   const lockerRoom = LockerRoom(room, base);   room.locker calls lockerRoom(json)
 * The room says:    near   someone is in the shop: how many are free?        ask { number }    open this one: shows the box
 *                   put { kind, variant }, take { id }                       shut   the door was closed            desk   shows the desk
 * and hears:        state { on, count, taken, message }    open { number, fresh, things, room }    things { number, things }    shut { message }
 *                   moved { ok, thing, things, code, message }    unsure: no answer yet, it goes on asking    say { message }
 * A code word is only kept here, in memory, while its locker is open. */
window.LockerRoom = (room, base = '../', { again = 4000, peek = 10000 } = {}) => {
  const h = RoomKit.h, lockers = Lockers(base), other = Lockers(base), wait = (ms) => new Promise((r) => setTimeout(r, ms)), tell = (v) => room.onLocker?.(JSON.stringify(v));      // `other` only looks, so it never gets in the way of a move
  let mine = null, asking = false, moving = false, timer = 0;
  const look = async () => { const s = await lockers.look(); tell({ do: 'state', ...s }); return s; };
  const forget = () => { clearTimeout(timer); mine = null; lockers.leave(); }, lost = (message) => { forget(); tell({ do: 'shut', message }); };

  /* What someone else with the same code word put in or took out, and whether management removed the locker. It never claims: one that
   * was removed stays removed. */
  const watch = () => { clearTimeout(timer); timer = setTimeout(async () => {
    const now = mine; if (!now) return; if (!moving && !document.hidden) { const r = await other.open(now.number, now.word, { claim: false }); if (now === mine && !moving) { if (r.ok) tell({ do: 'things', number: now.number, things: r.things }); else if (r.code === 'removed') { lost(r.message); look(); return; } else if (r.code === 'wrong') return lost("This locker isn't yours any more."); } }
    if (now === mine) watch(); }, peek); };

  /* ---- the box. A plain text field and no form: to the browser it must not look like a login. */
  const ask = async (number) => {
    if (asking) return; asking = true; try {
      const s = await look(); if (!s.on) return tell({ do: 'say', message: s.message }); const p = room.kit.panel(`Locker ${number}`); if (!p) return; let b = lockers.box(number), busy = false;
      const line = h('p', { class: 'rk-lead' }, b.text), say = h('p', { class: 'rk-dim', role: 'status' }), field = h('input', { type: 'text', class: 'rk-find', 'aria-label': 'Code word', maxlength: 30, autocomplete: 'off', autocapitalize: 'off', autocorrect: 'off', spellcheck: 'false', 'data-1p-ignore': true, 'data-lpignore': 'true', autofocus: true });
      const go = h('button', { type: 'button', class: 'rk-main', onclick: async () => {
        const word = field.value; if (busy) return; if (!word.trim()) { say.textContent = 'Type a code word first.'; field.focus(); return; }
        busy = go.disabled = true; say.textContent = 'One moment…'; const r = await lockers.open(number, word, { claim: !b.taken }); busy = go.disabled = false;
        if (r.ok) { p.close(); mine = { number, word }; tell({ do: 'open', number, fresh: r.fresh, things: r.things, room: r.room }); watch(); return; }
        if (!p.open) return; say.textContent = r.message; if ((r.code === 'wrong' && !b.taken) || r.code === 'removed') { await look(); b = lockers.box(number); line.textContent = b.text; go.textContent = b.taken ? 'Open it' : 'Make it mine'; }      // someone took it, or it was removed, while the box was open
        field.focus(); field.select(); } }, b.taken ? 'Open it' : 'Make it mine');
      field.addEventListener('keydown', (e) => { if (e.key === 'Enter') go.click(); });
      p.fill(line, field, say, h('div', { class: 'rk-row' }, go, h('button', { type: 'button', onclick: () => p.close() }, 'Not now')));
    } finally { asking = false; }
  };

  /* ---- a thing goes in or comes out. Without an answer it asks again until there is one: only then is it known who has the thing. */
  const move = async (f) => {
    if (moving) return; moving = true; let r; try { r = await f(); while (['unsure', 'busy'].includes(r.code)) { tell({ do: 'unsure' }); await wait(again); r = await lockers.again(); } } finally { moving = false; }
    if (['removed', 'wrong'].includes(r.code)) return lost(r.code === 'removed' ? r.message : "This locker isn't yours any more."); tell({ do: 'moved', ...r }); watch();
  };

  /* ---- the management desk */
  const count = (l) => { const n = {}; for (const t of l) n[t.kind] = (n[t.kind] ?? 0) + 1; return Object.entries(n).map(([k, v]) => `${v} ${k}${v > 1 ? 's' : ''}`).join(', ') || 'empty'; };
  const desk = () => {
    const p = room.kit.panel('Management', { wide: true }); if (!p) return; let password = '';
    const show = async (note = '') => {
      const r = await lockers.list(password); if (!p.open) return; if (!r.ok) return enter(r.message);
      const say = h('p', { class: 'rk-dim', role: 'status' }, note || (r.lockers.length ? `${r.lockers.length} ${r.lockers.length > 1 ? 'lockers are' : 'locker is'} taken.` : 'No locker is taken.')), rows = h('div', { class: 'lk-rows' });
      const draw = (sure = 0) => rows.replaceChildren(...r.lockers.map((l) => h('div', { class: 'lk-row', 'data-number': l.number }, h('b', {}, l.number), h('span', { class: 'lk-word' }, l.word), h('span', {}, count(l.things)), h('span', { class: 'rk-dim' }, `last opened ${l.used}`),
        l.id !== sure ? h('button', { type: 'button', onclick: () => { draw(l.id); rows.querySelector('.lk-no').focus(); } }, 'Remove') : h('div', { class: 'lk-sure' }, h('p', { class: 'rk-warn' }, `Remove locker ${l.number}${l.things.length ? ` and what is in it (${count(l.things)})` : ''}? That can't be undone.`),
          h('button', { type: 'button', class: 'lk-no', onclick: () => draw() }, 'Keep it'), h('button', { type: 'button', class: 'rk-main lk-yes', onclick: async (e) => { e.target.disabled = true; const a = await lockers.remove(password, l.id); if (!p.open) return; if (a.ok) look(); await show(a.ok ? `Locker ${a.removed} is removed.` : a.message); } }, 'Yes, remove it')))));
      draw(); p.fill(say, rows, h('div', { class: 'rk-row' }, h('button', { type: 'button', onclick: () => show() }, 'Look again'), h('button', { type: 'button', onclick: () => p.close() }, 'Done')));
    };
    const enter = (message) => {
      const say = h('p', { class: 'rk-dim', role: 'status' }, message), field = h('input', { type: 'password', class: 'rk-find', 'aria-label': 'The management password', autocomplete: 'off', autofocus: true }), go = h('button', { type: 'button', class: 'rk-main', onclick: async () => { if (!field.value || go.disabled) return; go.disabled = true; password = field.value; await show(); go.disabled = false; } }, 'Sign in');
      field.addEventListener('keydown', (e) => { if (e.key === 'Enter') go.click(); }); p.fill(h('p', { class: 'rk-lead' }, 'Every locker, what is in it, and its code word.'), field, say, h('div', { class: 'rk-row' }, go, h('button', { type: 'button', onclick: () => p.close() }, 'Not now')));
    };
    p.fill(h('p', { class: 'rk-dim' }, 'One moment…')); look().then((s) => { if (!p.open) return; if (s.on && s.manage) enter('For whoever runs the mall.'); else p.fill(h('p', { class: 'rk-lead' }, s.on ? 'The management desk is switched off.' : s.message), h('div', { class: 'rk-row' }, h('button', { type: 'button', onclick: () => p.close() }, 'Back'))); });
  };

  document.head.append(h('style', {}, '.lk-rows{display:grid;gap:6px;margin:14px 0}.lk-row{display:grid;grid-template-columns:3em minmax(6em,1fr) minmax(8em,2fr) 12em auto;gap:6px 16px;align-items:center;padding:8px 12px;border-radius:8px;background:#ffffff12}.lk-word{overflow-wrap:anywhere}.lk-sure{grid-column:1/-1;display:flex;flex-wrap:wrap;gap:10px;align-items:center}.lk-sure p{margin:0;flex:1 1 100%}@media(max-width:700px){.lk-row{grid-template-columns:3em 1fr auto}}'));
  return (json) => { const d = JSON.parse(json); ({ near: look, ask: () => ask(d.number), put: () => move(() => lockers.put({ kind: d.kind, variant: d.variant })), take: () => move(() => lockers.take(d.id)), shut: forget, desk })[d.do]?.(); };
};
