// Looking closely at a horse, and reviewing it: turn it, zoom in, painted or plain, a note, a verdict, and its printable file. Used at
// the pedestals in the 3D mall and by the plain page. Notes stay in this browser until someone downloads them at the front.
(() => {
  const h = RoomKit.h, KEY = 'stables:notes', AT = new URL('../horses/', location.href).href, today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
  const day = (d) => { const m = /^(\d{4})-(\d\d)-(\d\d)/.exec(d ?? ''); return m ? `${['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][m[2] - 1]} ${+m[3]}, ${m[1]}` : ''; };
  const MB = (n) => `${Math.max(1, Math.round(n / 1e6))} MB`, VERDICT = { approved: 'signed off', changes: 'needs changes' };

  /* ---- notes: { "Sophia": [{ round, verdict, note, date }] }. A note belongs to the round it was written on. */
  let mem = {}, kept = true; const load = () => { try { const v = JSON.parse(localStorage.getItem(KEY) ?? '{}'); return v && typeof v === 'object' ? v : {}; } catch { return mem; } };
  const save = (all) => { mem = all; try { localStorage.setItem(KEY, JSON.stringify(all)); kept = true; navigator.storage?.persist?.().catch(() => {}); } catch { kept = false; } changed(); };
  const heard = new Set(), changed = () => { for (const f of heard) f(); }; window.addEventListener('storage', (e) => { if (e.key === KEY) changed(); });      // also from another tab
  const entry = (name, round) => (load()[name] ?? []).find((n) => n.round === round) ?? null, before = (name, round) => (load()[name] ?? []).filter((n) => n.round < round).sort((a, b) => b.round - a.round);
  const write = (name, round, v) => { const all = load(), l = (all[name] ?? []).filter((n) => n.round !== round); if (v.verdict || v.note.trim()) l.push({ round, verdict: v.verdict ?? null, note: v.note.trim(), date: today() }); if (l.length) all[name] = l.sort((a, b) => a.round - b.round); else delete all[name]; save(all); };
  const list = () => Object.entries(load()).flatMap(([horse, l]) => l.map((n) => ({ horse, round: n.round, verdict: n.verdict ?? null, note: n.note, date: n.date }))).sort((a, b) => a.horse.localeCompare(b.horse) || a.round - b.round);
  const download = () => { const notes = list(), u = URL.createObjectURL(new Blob([JSON.stringify({ made: today(), notes }, null, 2) + '\n'], { type: 'application/json' })); h('a', { href: u, download: `horse-notes-${today()}.json` }).click(); setTimeout(() => URL.revokeObjectURL(u), 60000); return notes.length; };

  /* ---- the picture */
  const VS = `#version 300 es
in vec3 p; in vec3 n; in vec2 u; in vec4 c; uniform mat4 view; uniform mat3 spin; uniform vec3 mid; out vec3 N; out vec3 P; out vec2 U; out vec3 C;
void main() { P = spin * (p - mid); N = spin * n; U = u; C = c.rgb; gl_Position = view * vec4(P, 1.0); }`, FS = `#version 300 es
precision highp float; in vec3 N; in vec3 P; in vec2 U; in vec3 C; uniform sampler2D tex; uniform float paint; uniform vec3 eye; out vec4 o;
vec3 lin(vec3 v) { return mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045))); }
void main() {
  vec3 n = normalize(gl_FrontFacing ? N : -N), v = normalize(eye - P), a = mix(vec3(0.33, 0.325, 0.315), lin(C) * lin(texture(tex, U).rgb), paint), s = vec3(0.0);
  vec3 L[3] = vec3[3](normalize(vec3(-0.55, 0.75, 0.75)), normalize(vec3(0.9, 0.25, 0.45)), normalize(vec3(0.1, 0.5, -1.0))), K[3] = vec3[3](vec3(2.05, 1.95, 1.8), vec3(0.42, 0.5, 0.62), vec3(0.75, 0.78, 0.85));
  vec3 light = mix(vec3(0.20, 0.17, 0.15), vec3(0.50, 0.54, 0.60), n.y * 0.5 + 0.5);
  for (int i = 0; i < 3; i++) { float d = max(dot(n, L[i]), 0.0); light += K[i] * d; s += K[i] * pow(max(dot(n, normalize(L[i] + v)), 0.0), 26.0) * d * 0.075; }
  vec3 x = a * light * 0.72 + s; x = x * (1.0 + x * 0.12) / (1.0 + x * 0.55); o = vec4(mix(1.055 * pow(x, vec3(1.0 / 2.4)) - 0.055, x * 12.92, lessThan(x, vec3(0.0031308))), 1.0);
}`;
  async function fetchShape(file, tell) {
    const r = await fetch(AT + file); if (!r.ok) throw new Error(`the server answered ${r.status}`); tell?.('Unpacking…'); const b = await r.arrayBuffer(), v = new DataView(b); if (v.getUint32(0, false) !== 0x48525331) throw new Error("that isn't a horse");
    const n = v.getUint32(4, true), ni = v.getUint32(8, true), np = v.getUint32(12, true), paint = v.getUint32(16, true) === 1; let at = 20; const f = (k) => { const a = new Float32Array(b, at, n * k); at += n * k * 4; return a; };
    const s = { n, ni, paint, p: f(3), nor: f(3) }; if (paint) { s.uv = f(2); s.col = f(4); } s.ix = new Uint32Array(b, at, ni); at += ni * 4; s.png = np ? await createImageBitmap(new Blob([new Uint8Array(b, at, np)], { type: 'image/png' }), { colorSpaceConversion: 'none', premultiplyAlpha: 'none' }) : null; return s;
  }
  /** Shows a shape in a canvas and lets one turn it. Returns { paint(on), close() }. */
  function stage(canvas, s) {
    const gl = canvas.getContext('webgl2', { antialias: true, alpha: true, powerPreference: 'high-performance' }); if (!gl) throw new Error("this browser can't show 3D");
    const sh = (t, src) => { const x = gl.createShader(t); gl.shaderSource(x, src); gl.compileShader(x); if (!gl.getShaderParameter(x, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(x)); return x; }, pr = gl.createProgram(); gl.attachShader(pr, sh(gl.VERTEX_SHADER, VS)); gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, FS)); gl.linkProgram(pr); gl.useProgram(pr); const U = (k) => gl.getUniformLocation(pr, k);
    const put = (name, a, k) => { const l = gl.getAttribLocation(pr, name); if (l < 0) return; if (!a) { gl.vertexAttrib4f(l, 1, 1, 1, 1); return; } gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, a, gl.STATIC_DRAW); gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, k, gl.FLOAT, false, 0, 0); }; put('p', s.p, 3); put('n', s.nor, 3); put('u', s.uv, 2); put('c', s.col, 4); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, s.ix, gl.STATIC_DRAW);
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false); if (s.png) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, s.png); else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255])); gl.generateMipmap(gl.TEXTURE_2D); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    const lo = [9, 9, 9], hi = [-9, -9, -9]; for (let i = 0; i < s.p.length; i++) { const k = i % 3; if (s.p[i] < lo[k]) lo[k] = s.p[i]; if (s.p[i] > hi[k]) hi[k] = s.p[i]; } const mid = lo.map((x, i) => (x + hi[i]) / 2), size = Math.hypot(...hi.map((x, i) => x - lo[i])) / 2;
    gl.enable(gl.DEPTH_TEST); let yaw = -0.45, pitch = 0.12, far = 1, x0 = 0, y0 = 0, own = true, on = s.paint ? 1 : 0, dirty = true, gone = false, last = 0; const touch = new Map(), clamp = (v, a, b) => Math.min(b, Math.max(a, v));
    const draw = (t) => { if (gone) return; requestAnimationFrame(draw); const dt = Math.min(0.05, (t - last) / 1000 || 0); last = t; if (own && !matchMedia('(prefers-reduced-motion:reduce)').matches) { yaw += dt * 0.35; dirty = true; } const d = Math.min(devicePixelRatio || 1, 2), w = Math.round(canvas.clientWidth * d), g = Math.round(canvas.clientHeight * d); if (w && (canvas.width !== w || canvas.height !== g)) { canvas.width = w; canvas.height = g; dirty = true; } if (!dirty || !w) return; dirty = false;
      const fov = 0.5, asp = w / g, dist = size / Math.sin(fov / 2) / Math.min(1, asp) * 0.98 * far, f = 1 / Math.tan(fov / 2), near = Math.max(0.02, dist - size * 1.6), end = dist + size * 1.6; gl.viewport(0, 0, w, g); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      const cy = Math.cos(yaw), sy = Math.sin(yaw), cx = Math.cos(pitch), sx = Math.sin(pitch); gl.uniformMatrix3fv(U('spin'), false, [cy, sx * sy, -cx * sy, 0, cx, sx, sy, -sx * cy, cx * cy]); gl.uniform3f(U('mid'), ...mid); gl.uniform3f(U('eye'), -x0, -y0, dist);
      gl.uniformMatrix4fv(U('view'), false, [f / asp, 0, 0, 0, 0, f, 0, 0, 0, 0, (end + near) / (near - end), -1, x0 * f / asp, y0 * f, -dist * (end + near) / (near - end) + 2 * end * near / (near - end), dist]); gl.uniform1f(U('paint'), on); gl.drawElements(gl.TRIANGLES, s.ni, gl.UNSIGNED_INT, 0); };
    const zoom = (k) => { far = clamp(far * k, 0.16, 1.5); if (far >= 1) x0 = y0 = 0; dirty = true; }, move = (dx, dy) => { const k = far * size * 2.2 / canvas.clientHeight; x0 = clamp(x0 + dx * k, -size, size); y0 = clamp(y0 - dy * k, -size, size); }, turn = (dx, dy) => { yaw += dx * 0.009 * Math.max(0.35, Math.min(1, far)); pitch = clamp(pitch + dy * 0.009 * Math.max(0.35, Math.min(1, far)), -1.45, 1.45); };
    canvas.onpointerdown = (e) => { own = false; canvas.setPointerCapture(e.pointerId); touch.set(e.pointerId, [e.clientX, e.clientY]); }; canvas.onpointerup = canvas.onpointercancel = (e) => touch.delete(e.pointerId); canvas.oncontextmenu = (e) => e.preventDefault();
    canvas.onpointermove = (e) => { const p = touch.get(e.pointerId); if (!p) return; const dx = e.clientX - p[0], dy = e.clientY - p[1]; if (touch.size === 2) { const o = [...touch].find(([id]) => id !== e.pointerId)[1], a = Math.hypot(p[0] - o[0], p[1] - o[1]), b = Math.hypot(e.clientX - o[0], e.clientY - o[1]); if (a > 10) zoom(a / b); move(dx / 2, dy / 2); } else if (e.buttons & 2 || e.shiftKey) move(dx, dy); else turn(dx, dy); touch.set(e.pointerId, [e.clientX, e.clientY]); dirty = true; };
    canvas.onwheel = (e) => { e.preventDefault(); own = false; zoom(Math.exp(clamp(e.deltaY * (e.deltaMode ? 30 : 1), -120, 120) * 0.0016)); }; canvas.ondblclick = () => { yaw = -0.45; pitch = 0.12; far = 1; x0 = y0 = 0; dirty = true; };
    canvas.onkeydown = (e) => { const k = { ArrowLeft: [-12, 0], ArrowRight: [12, 0], ArrowUp: [0, -12], ArrowDown: [0, 12] }[e.key]; if (k) turn(...k); else if (e.key === '+' || e.key === '=') zoom(0.88); else if (e.key === '-') zoom(1.14); else return; own = false; dirty = true; e.preventDefault(); }; requestAnimationFrame(draw);
    return { paint(v) { on = v ? 1 : 0; dirty = true; }, get painted() { return on === 1; }, state: () => ({ yaw, pitch, far, on }), close() { gone = true; gl.getExtension('WEBGL_lose_context')?.loseContext(); s.png?.close?.(); } };
  }

  /** x: a horse from the catalog. kit: anything with panel(title, how) -> { fill, close, open }. next: shows the one after it (optional). */
  function open(x, kit, next) {
    if (!x?.model) return; const box = kit.panel(x.name, { wide: true, closed: () => { show?.close(); show = null; done(); } }); if (!box) return; let show = null; const done = flush;
    const canvas = h('canvas', { class: 'hv-canvas', tabindex: '0', 'aria-label': `${x.name} in 3D. Drag to turn it, use the wheel to zoom.` }), wait = h('p', { class: 'hv-wait', role: 'status' }, 'One moment…');
    const look = h('button', { type: 'button', class: 'hv-look', hidden: true, onclick: () => { show.paint(!show.painted); look.textContent = show.painted ? 'Show it plain grey' : 'Show it painted'; } }, 'Show it plain grey');
    const mine = entry(x.name, x.round) ?? { verdict: null, note: '' }, old = before(x.name, x.round), text = h('textarea', { rows: '6', maxlength: '4000', 'aria-label': `Your note about ${x.name}`, placeholder: 'What is good, what should change?' }); text.value = mine.note; let verdict = mine.verdict, timer = 0;
    const said = h('p', { class: 'rk-dim hv-said', role: 'status' }), pick = (v, label) => h('button', { type: 'button', 'data-verdict': v, 'aria-pressed': String(verdict === v), onclick: () => { verdict = verdict === v ? null : v; for (const b of picks.children) b.setAttribute('aria-pressed', String(b.dataset.verdict === verdict)); keep(); } }, label), picks = h('div', { class: 'hv-picks', role: 'group', 'aria-label': 'Your verdict' }, pick('approved', 'Sign it off'), pick('changes', 'Ask for changes'));
    const keep = () => { clearTimeout(timer); timer = 0; write(x.name, x.round, { verdict, note: text.value }); said.textContent = !kept ? "This browser doesn't keep notes. Download them before you close the page." : verdict || text.value.trim() ? 'Kept in this browser. Download all notes at the front of the Stables.' : ''; }; function flush() { if (timer) keep(); } text.oninput = () => { clearTimeout(timer); timer = setTimeout(keep, 400); }; text.onblur = flush;
    if (mine.note || mine.verdict) said.textContent = `Kept in this browser since ${day(mine.date)}.`;
    const stl = h('p', { class: 'hv-stl', hidden: true }), file = `stl/${x.slug}-r${x.round}.stl`; fetch(AT + file, { method: 'HEAD', cache: 'no-store' }).then((r) => { const n = +r.headers.get('content-length'); if (!r.ok || !n || /html/.test(r.headers.get('content-type') ?? '')) return; stl.append(h('a', { href: AT + file, download: `${x.name} R${x.round}.stl`, class: 'hv-get' }, `Download the STL (${MB(n)})`), x.status === 'approved' ? 'The full model, for printing.' : 'Still in review: this round may not be the last.'); stl.hidden = false; }).catch(() => {});
    box.fill(h('div', { class: 'hv' }, h('div', { class: 'hv-stage' }, canvas, wait, h('div', { class: 'hv-tools' }, look, h('span', {}, matchMedia('(pointer:coarse)').matches ? 'Drag to turn, pinch to zoom' : 'Drag to turn, wheel to zoom, right button to move'))),
      h('div', { class: 'hv-side' }, h('p', { class: `hv-status hv-${x.status}` }, `Round ${x.round}: ${x.status === 'approved' ? 'signed off' : 'in review'}`), h('p', {}, `${x.kind}. ${x.coat}.${x.by ? ` Sculpted by ${x.by}.` : ''}`), h('h3', {}, 'Your review'), picks, text, said,
        old.map((n) => h('div', { class: 'hv-old' }, h('b', {}, `About round ${n.round}, an earlier one`), h('span', {}, [n.verdict && VERDICT[n.verdict], day(n.date)].filter(Boolean).join(', ')), n.note && h('p', {}, n.note))), stl, next && h('p', {}, h('button', { type: 'button', onclick: () => { box.close(); next(); } }, 'Next horse')))));
    fetchShape(x.model, (t) => { wait.textContent = t; }).then((s) => { if (!box.open) return; show = stage(canvas, s); wait.hidden = true; look.hidden = !s.paint; api.stage = show; }).catch((e) => { wait.textContent = `It couldn't be shown. ${e.message}`; });
  }

  /** The desk at the front: everything written so far, and one file with all of it. */
  function desk(kit) {
    const box = kit.panel('Your notes on the horses'); if (!box) return; const all = list(), say = h('p', { class: 'rk-dim', role: 'status' });
    if (!all.length) return box.fill(h('p', {}, 'No notes yet. Go up to a horse on its pedestal, look at it from all sides, and write what you think. Blue pedestals wait for a verdict, gold ones are signed off.'), h('div', { class: 'rk-row' }, h('button', { type: 'button', class: 'rk-main', onclick: () => box.close() }, 'OK')));
    let sure = false; const wipe = h('button', { type: 'button', onclick: () => { if (!sure) { sure = true; wipe.textContent = 'Really delete all notes?'; return; } save({}); box.close(); } }, 'Delete all notes');
    box.fill(h('p', {}, `${all.length} ${all.length === 1 ? 'note' : 'notes'}, kept in this browser only. Download them to pass them on.`), h('div', { class: 'rk-row' }, h('button', { type: 'button', class: 'rk-main', onclick: () => { download(); say.textContent = 'Downloaded. Your notes stay here too, until you delete them.'; } }, 'Download all notes'), wipe), say, h('div', { class: 'hv-all' }, all.map((n) => h('div', { class: 'hv-old' }, h('b', {}, `${n.horse}, round ${n.round}`), h('span', {}, [n.verdict && VERDICT[n.verdict], day(n.date)].filter(Boolean).join(', ')), n.note && h('p', {}, n.note)))));
  }

  /** What someone wrote about it, in a few words, for the prompt at the pedestal. */
  const says = (name, round) => { const n = entry(name, round); if (n) return n.verdict ? `You: ${VERDICT[n.verdict]}${n.note ? ', with a note' : ''}.` : 'You wrote a note.'; const o = before(name, round)[0]; return o ? `You wrote about round ${o.round}. This is a newer one.` : ''; };
  const api = window.Horses = { open, desk, says, list, download, count: () => list().length, onChange: (f) => heard.add(f), stage: null };
})();
