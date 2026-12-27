// The bar under a book: chapters, letter size, night colours, and it remembers your place. Esc or F8 goes back.
(() => {
  const h = (t, a = {}, ...k) => { const e = Object.assign(document.createElement(t), a); e.append(...k); return e; }, id = location.pathname.split('/').at(-2), key = 'book:' + id;
  const load = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch { return d; } }, save = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} };
  let host = null; try { if (parent !== window && parent.roomkitHost) host = parent.roomkitHost; } catch {}
  const leave = () => { if (host) host.leave(window); else location.href = '../'; }, look = load('book:look', { size: 19, night: false }), root = document.documentElement;
  const apply = () => { root.style.setProperty('--size', look.size + 'px'); root.classList.toggle('night', look.night); document.body.classList.toggle('night', look.night); save('book:look', look); };
  const part = () => scrollY / Math.max(1, root.scrollHeight - innerHeight), keep = (f) => { const p = part(); f(); scrollTo(0, p * (root.scrollHeight - innerHeight)); };
  const heads = [...document.querySelectorAll('h1,h2,h3')].filter((e) => e.textContent.trim() && !/project gutenberg/i.test(e.textContent)).slice(0, 200);
  const go = h('select', { ariaLabel: 'Go to a chapter', onchange: () => heads[+go.value]?.scrollIntoView() }, h('option', { value: '', textContent: 'Chapters' }), ...heads.map((e, i) => h('option', { value: String(i), textContent: e.textContent.trim().replace(/\s+/g, ' ').slice(0, 60) })));
  const at = h('output'), button = (textContent, ariaLabel, onclick, className = '') => h('button', { type: 'button', textContent, ariaLabel, title: ariaLabel, onclick, className });
  apply(); document.body.append(h('div', { id: 'rd' }, button('‹ Back', 'Put the book back', leave), go, button('A−', 'Smaller letters', () => keep(() => { look.size = Math.max(14, look.size - 1); apply(); })), button('A+', 'Larger letters', () => keep(() => { look.size = Math.min(30, look.size + 1); apply(); })), button('Night', 'Dark or light page', () => { look.night = !look.night; apply(); }, 'far'), at));
  let t = 0; const show = () => { at.textContent = Math.round(part() * 100) + '%'; clearTimeout(t); t = setTimeout(() => save(key, part()), 300); };
  const was = load(key, 0); if (was > 0.001 && !location.hash) { const back = () => scrollTo(0, was * (root.scrollHeight - innerHeight)); back(); addEventListener('load', back, { once: true }); }
  addEventListener('scroll', show, { passive: true }); show(); document.body.tabIndex = -1; document.body.focus({ preventScroll: true });
  addEventListener('keydown', (e) => { if (e.key === 'Escape' || e.code === 'F8') { e.preventDefault(); leave(); } });
})();
