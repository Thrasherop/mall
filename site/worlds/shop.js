// Getting a world: ask the player's name once, ask the service, start the download. Used by the 3D shop and the plain page.
// The service decides everything; this only shows what it says. The name stays in this browser and goes only to the service.
(() => {
  const h = RoomKit.h, KEY = 'worlds:name', at = new URL('../worlds/', location.href).href; let mem = '';
  const name = { get() { try { return localStorage.getItem(KEY) ?? mem; } catch { return mem; } }, set(v) { mem = v; try { localStorage.setItem(KEY, v); } catch {} } };
  const size = (n) => n >= 1e9 ? `${(n / 1e9).toFixed(1)} GB` : `${Math.max(1, Math.round(n / 1e6))} MB`;
  const list = async () => { try { const r = await fetch(at + 'list', { cache: 'no-store' }); if (!r.ok) throw 0; return await r.json(); } catch { return { open: false, message: "The storeroom can't be reached right now.", worlds: [] }; } };
  const p = (t, c) => h('p', c ? { class: c } : {}, t), button = (t, act, main) => h('button', { type: 'button', class: main ? 'rk-main' : '', onclick: act }, t), row = (...b) => h('div', { class: 'rk-row' }, b);

  // One question: which name did you play with?
  const form = (say, then, warn) => { const i = h('input', { class: 'rk-find', name: 'player', value: name.get(), maxlength: '16', autocomplete: 'off', spellcheck: 'false', 'aria-label': 'Your Minecraft player name', autofocus: true });
    return h('form', { onsubmit: (e) => { e.preventDefault(); const v = i.value.trim(); if (!/^[A-Za-z0-9_]{3,16}$/.test(v)) { note.textContent = 'A player name has 3 to 16 letters, digits or underscores.'; i.focus(); return; } note.textContent = ''; name.set(v); then(); } }, warn && p(warn, 'rk-warn'), p(say), i, note, h('div', { class: 'rk-row' }, h('button', { type: 'submit', class: 'rk-main' }, 'OK'))); };
  const note = h('p', { class: 'rk-bad', role: 'status' });

  const HOW = (v) => ['Unzip it. You get one folder with the world’s name.', 'In Minecraft Java Edition: Singleplayer, pick any world, Edit, Open World Folder, and go up one folder, to “saves”.', 'Put the unzipped folder there. The world is in your list the next time you open it.', `Use ${v ? `Minecraft ${v}` : 'the version it was played with'} or newer. Your items come with you if you play with the same account.`];
  const steps = (v) => h('ol', {}, HOW(v).map((t) => h('li', {}, t)));

  /** kit: anything with panel(title) -> { fill, close, open } */
  async function take(id, kit, known) {
    const w = known ?? (await list()).worlds.find((x) => x.id === id), box = kit.panel(w?.name ?? 'Block by Block'); if (!box) return; note.textContent = '';
    if (!w) return box.fill(p("This world can't be had right now."), row(button('OK', () => box.close(), true)));
    const change = (warn) => box.fill(form('Which player name did you use on this world?', () => go(false), warn));
    const go = async (sure) => {
      if (!w.anyone && !name.get()) return change(); box.fill(p('One moment…'));
      let r; try { const q = await fetch(at + 'ask', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ world: w.id, name: w.anyone ? undefined : name.get(), sure }) }); r = await q.json(); } catch { r = { code: 'away', message: "The storeroom can't be reached right now." }; }
      if (!box.open) return;
      if (r.code === 'running') return box.fill(p(r.message, 'rk-warn'), row(button('Take it anyway', () => go(true), true), button('Not now', () => box.close())));
      if (r.code === 'notyours' || r.code === 'badname') return change(r.message);
      if (!r.link) return box.fill(p(r.message ?? 'That didn’t work.', 'rk-warn'), row(button('Try again', () => go(sure), true), button('Close', () => box.close())));
      // A download in a hidden frame leaves this page alone. If a page comes back instead, it didn't start.
      document.getElementById('world-dl')?.remove(); const f = h('iframe', { id: 'world-dl', hidden: true, src: r.link, title: 'Download' }); f.onload = () => { let t = ''; try { t = JSON.parse(f.contentDocument.body.textContent).message; } catch {} if (t && box.open) box.fill(p(t, 'rk-warn'), row(button('Try again', () => go(sure), true), button('Close', () => box.close()))); }; document.body.append(f);
      box.fill(p(`Your copy is on its way: ${size(r.bytes)}. Your browser shows how far it is.`), p('To play it:'), steps(w.version), row(button('OK', () => box.close(), true)));
    };
    await go(false);
  }
  const rename = (kit) => { const box = kit.panel('Your player name'); if (!box) return; note.textContent = ''; box.fill(form('The name you play Minecraft with. It stays in this browser, and is only used to check that you’ve played on a world.', () => { box.fill(p(`Thanks, ${name.get()}.`), row(button('OK', () => box.close(), true))); })); };
  const help = (kit) => { const box = kit.panel('Opening a world at home'); box?.fill(steps(), row(button('OK', () => box.close(), true))); };
  window.Worlds = { list, take, rename, help, size, name };
})();
