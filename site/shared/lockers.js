/* The lockers' storage, for the locker room: opening one, putting things in and taking them out, and the management terminal. No looks here.
 * mall-db keeps them behind /db/; its README lists what can be asked. It may be missing or down: then look() says { on: false }.
 *   const lockers = Lockers('../')
 *   await lockers.look()                  { on, count, room, taken: [7, …], manage, ask }
 *   lockers.box(7)                        { taken, text } from the last look(): show text right at the input, before anything is typed
 *   await lockers.open(7, 'plum jam')     { ok, number, fresh, things: [{ id, kind, variant }], room }     fresh: it was free, and is yours now
 *   await lockers.open(7, 'plum jam', { claim: false })     never takes a free one: code 'removed' then. For a locker that box() called taken, and to
 *                                         look again at one that is open
 *   await lockers.put({ id })             a thing from the floor; or { kind, variant } from the hand (held.drop)     { ok, thing, things }
 *   await lockers.take(id)                into the hand { ok, thing, things }; or take(id, { zone, x, y, z, turn }) onto the floor { ok, item, things }
 *   lockers.leave()                       forgets the number and the code word
 *   await lockers.list(password)          { ok, lockers: [{ id, number, word, made, used, things }] };  remove(password, id)  { ok, removed }
 * The input for the code word must not look like a login, or the browser offers to save it or to fill in a real password: <input type="text"
 * autocomplete="off" autocapitalize="off" spellcheck="false" maxlength="30">, never type="password", no <form>, and nothing called "password" or
 * "username" in its name, id or label. Call it a code word. Only the management terminal (list, remove) asks for a password.
 * If it didn't work: { ok: false, code, message }, and message is for the visitor. Show a thing in its new place only when ok is true.
 * code 'unsure': no answer came, so nobody knows yet whether it moved. Leave everything as it is shown and call again() until the code is
 * another one: it sends the very same move, which can't happen twice. put() and take() wait for that. */
window.Lockers = (base = '../', { pause = 1500, patience = 10000 } = {}) => {
  const OFF = { ok: false, code: 'off', message: "The lockers aren't available right now." }, UNSURE = { ok: false, code: 'unsure', message: "The locker didn't answer. Try again in a moment." }, BUSY = { ok: false, code: 'busy', message: 'One thing at a time, please.' };
  let seen = null, mine = null, waiting = null, busy = false;      // what look() said last; the open locker; the move that has no answer yet; whether one is on its way
  const wait = (ms) => new Promise((r) => setTimeout(r, ms)), code = () => Array.from(crypto.getRandomValues(new Uint8Array(12)), (b) => b.toString(16).padStart(2, '0')).join('');
  /** The service's answer, or null if there was none. A broken service (500) or a missing one ({ off }) is none: it may have moved the thing before. */
  const send = async (what, v) => { try { const a = await fetch(`${base}db/${what}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(v), signal: AbortSignal.timeout(patience) }), r = await a.json(); return r.off || r.code === 'broken' || (!a.ok && !r.code) ? null : { ...r, ok: a.ok }; } catch { return null; } };
  const settle = async () => {
    busy = true; try {
      for (let i = 0; i < 3; i++) {
        if (i) await wait(pause * i); const r = await send(waiting.what, waiting.v);
        if (r && !(waiting.asked && ['slow', 'closed'].includes(r.code))) { waiting = null; return r; } if (!r) waiting.asked = true;      // "not now" says nothing about the time before
      }
      return UNSURE;
    } finally { busy = false; }
  };
  const move = (what, v) => { if (busy) return BUSY; if (waiting) return UNSURE; if (!mine) return { ok: false, code: 'shut', message: 'Open a locker first.' }; waiting = { what, v: { ...mine, once: code(), ...v }, asked: false }; return settle(); };
  return {
    async look() { try { const a = await fetch(`${base}db/state`, { cache: 'no-store', signal: AbortSignal.timeout(patience) }), r = await a.json(); if (a.ok && r.lockers) { seen = r.lockers; return { on: true, ...seen }; } } catch {} seen = null; return { on: false, message: OFF.message }; },
    box(number) { if (!seen) return { taken: false, text: '' }; const taken = seen.taken.includes(number); return { taken, text: seen.ask[taken ? 'open' : 'claim'].replace('{number}', number) }; },
    async open(number, word, { claim = true } = {}) { mine = null; const r = await send('locker', { number, word, claim }) ?? OFF; if (r.ok) mine = { number, word }; return r; },
    async put(thing) { return move('locker/put', thing.id !== undefined ? { id: thing.id } : { kind: thing.kind, variant: thing.variant }); },
    async take(id, to) { return move('locker/take', to ? { id, to } : { id }); },
    async again() { return busy ? BUSY : waiting ? settle() : { ok: false, code: 'none', message: '' }; },
    leave() { mine = null; },
    async list(password) { return await send('lockers', { password }) ?? OFF; },
    async remove(password, id) { return await send('lockers/remove', { password, id }) ?? OFF; },
  };
};
