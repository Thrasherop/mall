#!/usr/bin/env node
// Looks for faults in the shape of the mall, with every room loaded behind its shopfront. No browser needed, only Godot:
//   GODOT=<Godot 4.7.2> node tests/geometry.mjs [dist] [the arcade's dist, or else the one the mall was built with] [--skip <shop id>] [--all]
// 1. Flashing: two faces in (nearly) the same place, which a visitor can see from somewhere. The graphics card then picks
//    one or the other, differently for every step.
// 2. Holes: places a visitor can look through and see nothing, or the sky where no window is.
// 3. The camera: standing as close to a wall as one can get, or at the top of a jump, it must not look through anything.
// 4. The body: nothing one sees may be walked through, nothing may stop one that can't be seen, and no way leads out of the building.
// 5. Slits: narrow openings through which one sees into the hollow of a model, or the space between two rooms.
// 6. Rooms seen from outside: from the walkways, a room's own roof must not show through the glass above its shopfront.
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { spawnSync } from 'node:child_process';
const ROOT = path.resolve(import.meta.dirname, '..'), args = process.argv.slice(2), ALL = args.includes('--all'), skip = args.filter((a, i) => args[i - 1] === '--skip'), dirs = args.filter((a, i) => !a.startsWith('--') && args[i - 1] !== '--skip'), dist = path.resolve(dirs[0] ?? path.join(ROOT, 'dist')), last = path.join(ROOT, '.cache/arcade'), arcade = path.resolve(dirs[1] ?? (fs.existsSync(last) ? fs.readFileSync(last, 'utf8').trim() : path.join(ROOT, '../arcade/dist')));      // without a folder: the one the mall was last built with
{ const shop = JSON.parse(fs.readFileSync(path.join(dist, 'mall.json'), 'utf8')).shops.find((s) => s.room === 'arcade'); if (shop && !skip.includes(shop.id)) { const f = path.join(arcade, 'catalog.json'), doors = fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')).layout?.doors?.length ?? 1 : 0, need = (shop.floors ?? [1]).length * (shop.wide ?? 1); console.log(`     the arcade: ${arcade}`); if (doors !== need) { console.error(doors ? `That arcade has ${doors} door${doors === 1 ? '' : 's'}, but shops.json gives it ${need}. It is another version: name the right folder, or use --skip ${shop.id}.` : 'There is no built arcade there. Name its dist folder, or use --skip ' + shop.id + '.'); process.exit(2); } } }

// What is allowed, and why. A line here needs a reason that holds for every visitor.
const SKY = /roof_bay|end_wall/;                    // the glass roof and the fan windows: the only places the sky may be seen through
const BITS = 24, STEPS = 3;                         // the web's depth buffer, and how many of its steps two faces must be apart
const PIXELS = 800;                                 // pixels per metre at 1 m away, on a screen of 1080 lines
const SMALL = 1e-4, HAIR = 5e-4, SEEN = 6;          // overlaps below 1 cm², narrower than half a mm, or smaller than this many pixels from everywhere, are nothing
const DEEP = 0.16;                                  // a body is 60 cm wide; what reaches in less than 14 cm, such as a skirting board, is no matter
const FAR = 0.88;                                   // machines keep 40 cm free beside them, so nobody gets stuck between two
const HOLLOW = 0.9;                                 // smaller hidden spaces, in m³, are behind and under furniture
const MOVES = /steps$|[/]body$/;                     // escalator steps carry you; a game's own cabinet is no part of this
const LOOSE = /lamp|lantern|planter|plant|chandelier/;
const VEIL = /front of [^/]*[/]quad$/;                   // hides a room that isn't drawn from far away
const SIDES = /in front of Arcade[/](box|plane|@MeshInstance3D@[0-9]+)$/;      // 35 cm are open between the arcade's escalator and its wall: one sees the wall's finished side there
// Two more rules are in the code below: faces of exactly the same plain colour and finish may lie on each other (both draw the
// same pixel), and see-through faces may lie on each other (they don't write depth, so they are only ever drawn in order).

const load = (dir, state) => { const j = JSON.parse(fs.readFileSync(path.join(dir, state + '.json'), 'utf8')), b = fs.readFileSync(path.join(dir, state + '.bin')); return { ...j, v: new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)) }; };
let seed = 7; const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };

// ---------------------------------------------------------------- what a line of sight hits
function rays(s) {
  const v = s.v, n = v.length / 9, of = new Int32Array(n), order = new Int32Array(n), mid = new Float32Array(n * 3), lo = new Float32Array(n * 3), hi = new Float32Array(n * 3);
  s.things.forEach((t, i) => of.fill(i, t.from, t.to));
  for (let i = 0; i < n; i++) { order[i] = i; for (let a = 0; a < 3; a++) { const p = v[i * 9 + a], q = v[i * 9 + 3 + a], r = v[i * 9 + 6 + a]; lo[i * 3 + a] = Math.min(p, q, r); hi[i * 3 + a] = Math.max(p, q, r); mid[i * 3 + a] = (lo[i * 3 + a] + hi[i * 3 + a]) / 2; } }
  const box = new Float32Array(n * 12), kids = new Int32Array(n * 4); let used = 1;      // box: 6 numbers a node; kids: first child, or -(start) - 1 and a count
  const build = (me, from, to) => {
    const a = [1e9, 1e9, 1e9], b = [-1e9, -1e9, -1e9], c = [1e9, 1e9, 1e9], d = [-1e9, -1e9, -1e9];
    for (let k = from; k < to; k++) for (let x = 0, i = order[k] * 3; x < 3; x++, i++) { a[x] = Math.min(a[x], lo[i]); b[x] = Math.max(b[x], hi[i]); c[x] = Math.min(c[x], mid[i]); d[x] = Math.max(d[x], mid[i]); }
    for (let x = 0; x < 3; x++) { box[me * 6 + x] = a[x] - 1e-5; box[me * 6 + 3 + x] = b[x] + 1e-5; }
    let ax = 0; for (let x = 1; x < 3; x++) if (d[x] - c[x] > d[ax] - c[ax]) ax = x;
    if (to - from <= 4 || d[ax] - c[ax] < 1e-6) { kids[me * 2] = -from - 1; kids[me * 2 + 1] = to - from; return; }
    // split where the two halves' surfaces cost least
    const B = 12, cnt = new Array(B).fill(0), bl = [], bh = [], w = B / (d[ax] - c[ax]), slot = (i) => Math.min(B - 1, Math.floor((mid[i * 3 + ax] - c[ax]) * w)); for (let i = 0; i < B; i++) { bl.push([1e9, 1e9, 1e9]); bh.push([-1e9, -1e9, -1e9]); }
    for (let k = from; k < to; k++) { const i = order[k], q = slot(i); cnt[q]++; for (let x = 0; x < 3; x++) { bl[q][x] = Math.min(bl[q][x], lo[i * 3 + x]); bh[q][x] = Math.max(bh[q][x], hi[i * 3 + x]); } }
    const cost = (f, t) => { const l = [1e9, 1e9, 1e9], h = [-1e9, -1e9, -1e9]; let m = 0; for (let q = f; q < t; q++) if (cnt[q]) { m += cnt[q]; for (let x = 0; x < 3; x++) { l[x] = Math.min(l[x], bl[q][x]); h[x] = Math.max(h[x], bh[q][x]); } } if (!m) return 0; const e = h.map((y, x) => y - l[x]); return m * (e[0] * e[1] + e[1] * e[2] + e[2] * e[0]); };
    let best = 1, low = Infinity; for (let q = 1; q < B; q++) { const y = cost(0, q) + cost(q, B); if (y < low) { low = y; best = q; } }
    let i = from, j = to - 1; while (i <= j) { if (slot(order[i]) < best) i++; else { const t = order[i]; order[i] = order[j]; order[j--] = t; } } if (i === from || i === to) i = (from + to) >> 1;
    const l = used; used += 2; kids[me * 2] = l; kids[me * 2 + 1] = 0; build(l, from, i); build(l + 1, i, to);
  }; build(0, 0, n);
  const show = s.shown.map((l) => { const m = new Uint8Array(s.things.length); for (const i of l) m[i] = 1; return m; }), clear = Uint8Array.from(s.things, (t) => t.clear && t.look !== 'portal' ? 1 : 0), stack = new Int32Array(128);
  /** The first solid thing on the way: [triangle, distance], or null. `far` ends the search; `through` collects see-through things. */
  const cast = (kind, ox, oy, oz, dx, dy, dz, far = 1e9, any = false, through = null) => {
    const m = show[kind], ix = 1 / dx, iy = 1 / dy, iz = 1 / dz; let sp = 0, hit = -1; stack[sp++] = 0;
    while (sp) { const me = stack[--sp], q = me * 6; let a = (box[q] - ox) * ix, b = (box[q + 3] - ox) * ix, t0 = Math.min(a, b), t1 = Math.max(a, b); a = (box[q + 1] - oy) * iy; b = (box[q + 4] - oy) * iy; t0 = Math.max(t0, Math.min(a, b)); t1 = Math.min(t1, Math.max(a, b)); a = (box[q + 2] - oz) * iz; b = (box[q + 5] - oz) * iz; t0 = Math.max(t0, Math.min(a, b)); t1 = Math.min(t1, Math.max(a, b)); if (t1 < 0 || t0 > t1 || t0 > far) continue;
      const k = kids[me * 2]; if (k > 0) { stack[sp++] = k; stack[sp++] = k + 1; continue; }
      for (let e = -k - 1, end = e + kids[me * 2 + 1]; e < end; e++) { const i = order[e], g = of[i]; if (!m[g] || (clear[g] && !through)) continue; const p = i * 9, x = v[p], y = v[p + 1], z = v[p + 2], ax = v[p + 3] - x, ay = v[p + 4] - y, az = v[p + 5] - z, bx = v[p + 6] - x, by = v[p + 7] - y, bz = v[p + 8] - z, hx = dy * bz - dz * by, hy = dz * bx - dx * bz, hz = dx * by - dy * bx, det = ax * hx + ay * hy + az * hz; if (Math.abs(det) < 1e-12) continue;
        const f = 1 / det, sx = ox - x, sy = oy - y, sz = oz - z, u = f * (sx * hx + sy * hy + sz * hz); if (u < 0 || u > 1) continue; const cx = sy * az - sz * ay, cy = sz * ax - sx * az, cz = sx * ay - sy * ax, w = f * (dx * cx + dy * cy + dz * cz); if (w < 0 || u + w > 1) continue; const t = f * (bx * cx + by * cy + bz * cz); if (t <= 0 || t >= far) continue;
        if (clear[g]) { through.push(g); continue; } far = t; hit = i; if (any) return [i, t]; } }
    return hit < 0 ? null : [hit, far]; };
  return { of, show, cast };
}

// ---------------------------------------------------------------- 1. two faces in one place
function flashing(s, R) {
  const v = s.v, n = v.length / 9, N = new Float64Array(n * 4), bins = new Map(), WIDE = 0.02, unit = (z) => z * z * (s.far - s.near) / (s.far * s.near) / 2 ** BITS;      // metres that one step of the depth buffer covers, z metres away
  for (let i = 0; i < n; i++) { const p = i * 9, ax = v[p + 3] - v[p], ay = v[p + 4] - v[p + 1], az = v[p + 5] - v[p + 2], bx = v[p + 6] - v[p], by = v[p + 7] - v[p + 1], bz = v[p + 8] - v[p + 2]; let x = ay * bz - az * by, y = az * bx - ax * bz, z = ax * by - ay * bx; const l = Math.hypot(x, y, z); if (l < SMALL) continue; x /= l; y /= l; z /= l;
    const m = Math.max(Math.abs(x), Math.abs(y), Math.abs(z)), f = (Math.abs(x) > m - 1e-4 ? x : Math.abs(y) > m - 1e-4 ? y : z) < 0 ? -1 : 1; x *= f; y *= f; z *= f; const d = x * v[p] + y * v[p + 1] + z * v[p + 2]; N.set([x, y, z, d], i * 4);
    const near = (c) => { const q = c * 60, r = Math.round(q), e = q - r; return Math.abs(e) > 0.45 ? [r, r + Math.sign(e)] : [r]; }; for (const a of near(x)) for (const b of near(y)) for (const c of near(z)) { const k = `${a},${b},${c},${Math.floor(d / WIDE)}`, l = bins.get(k); if (l) l.push(i); else bins.set(k, [i]); } }
  const pairs = new Map(), T = s.things, done = new Set(), P = new Float64Array(64), Q = new Float64Array(64);
  const meet = (i, j) => {                          // cut one triangle with the sides of the other; what is left is where they overlap
    const a = R.of[i], b = R.of[j]; if (T[a].clear && T[b].clear) return; if (T[a].same && T[a].same === T[b].same) return;
    const nx = N[i * 4], ny = N[i * 4 + 1], nz = N[i * 4 + 2]; if (Math.abs(nx * N[j * 4] + ny * N[j * 4 + 1] + nz * N[j * 4 + 2]) < 0.9998) return;
    let A = P, B = Q, c = 3; for (let k = 0; k < 9; k++) A[k] = v[j * 9 + k]; const p = i * 9, ox = v[p], oy = v[p + 1], oz = v[p + 2], turn = Math.sign(nx * ((v[p + 4] - oy) * (v[p + 8] - oz) - (v[p + 5] - oz) * (v[p + 7] - oy)) + ny * ((v[p + 5] - oz) * (v[p + 6] - ox) - (v[p + 3] - ox) * (v[p + 8] - oz)) + nz * ((v[p + 3] - ox) * (v[p + 7] - oy) - (v[p + 4] - oy) * (v[p + 6] - ox)));
    for (let e = 0; e < 3 && c; e++) { const q = p + e * 3, r = p + ((e + 1) % 3) * 3, ex = v[r] - v[q], ey = v[r + 1] - v[q + 1], ez = v[r + 2] - v[q + 2], sx = turn * (ny * ez - nz * ey), sy = turn * (nz * ex - nx * ez), sz = turn * (nx * ey - ny * ex), sd = sx * v[q] + sy * v[q + 1] + sz * v[q + 2]; let m = 0;
      for (let k = 0; k < c; k++) { const g = k * 3, h = ((k + 1) % c) * 3, dg = A[g] * sx + A[g + 1] * sy + A[g + 2] * sz - sd, dh = A[h] * sx + A[h + 1] * sy + A[h + 2] * sz - sd; if (dg >= 0) { B[m * 3] = A[g]; B[m * 3 + 1] = A[g + 1]; B[m * 3 + 2] = A[g + 2]; m++; } if ((dg > 0 && dh < 0) || (dg < 0 && dh > 0)) { const f = dg / (dg - dh); for (let x = 0; x < 3; x++) B[m * 3 + x] = A[g + x] + (A[h + x] - A[g + x]) * f; m++; } }
      const t = A; A = B; B = t; c = m; }
    if (c < 3) return; let x = 0, y = 0, z = 0, cx = 0, cy = 0, cz = 0, g0 = 1e9, g1 = -1e9;
    for (let k = 0; k < c; k++) { const g = k * 3, h = ((k + 1) % c) * 3; x += (A[g + 1] - A[1]) * (A[h + 2] - A[2]) - (A[g + 2] - A[2]) * (A[h + 1] - A[1]); y += (A[g + 2] - A[2]) * (A[h] - A[0]) - (A[g] - A[0]) * (A[h + 2] - A[2]); z += (A[g] - A[0]) * (A[h + 1] - A[1]) - (A[g + 1] - A[1]) * (A[h] - A[0]); cx += A[g] / c; cy += A[g + 1] / c; cz += A[g + 2] / c; const d = A[g] * nx + A[g + 1] * ny + A[g + 2] * nz - N[i * 4 + 3]; g0 = Math.min(g0, d); g1 = Math.max(g1, d); }
    const area = Math.hypot(x, y, z) / 2; if (area < SMALL) return; let long = 0; for (let k = 1; k < c; k++) long = Math.max(long, Math.hypot(A[k * 3] - A[0], A[k * 3 + 1] - A[1], A[k * 3 + 2] - A[2])); if (area < long * HAIR) return; const gap = g0 * g1 < 0 ? 0 : Math.min(Math.abs(g0), Math.abs(g1)); if (gap > unit(s.far * 0.8) * STEPS) return;
    const k = `${Math.min(a, b)} ${Math.max(a, b)} ${Math.round(nx * 9)} ${Math.round(ny * 9)} ${Math.round(nz * 9)}`; let o = pairs.get(k); if (!o) pairs.set(k, o = { a, b, area: 0, spots: [] }); o.area += area; o.spots.push([cx, cy, cz, nx, ny, nz, gap, area]);
  };
  for (const [key, list] of bins) { const [a, b, c, d] = key.split(','), next = bins.get(`${a},${b},${c},${+d + 1}`), l = next ? list.concat(next) : list, own = list.length; if (l.length < 2) continue;
    const ax = Math.abs(a) < 40 ? 0 : 2, bx = Math.abs(b) < 40 ? 1 : ax === 0 ? 2 : 0, x0 = (i, x) => Math.min(v[i * 9 + x], v[i * 9 + 3 + x], v[i * 9 + 6 + x]), x1 = (i, x) => Math.max(v[i * 9 + x], v[i * 9 + 3 + x], v[i * 9 + 6 + x]);
    const e = l.map((i, k) => ({ i, first: k < own, a0: x0(i, ax), a1: x1(i, ax), b0: x0(i, bx), b1: x1(i, bx) })).sort((p, q) => p.a0 - q.a0); let on = [];
    for (const t of e) { on = on.filter((o) => o.a1 > t.a0 + 1e-4); for (const o of on) if ((o.first || t.first) && o.b1 > t.b0 + 1e-4 && t.b1 > o.b0 + 1e-4) { const id = o.i < t.i ? o.i * n + t.i : t.i * n + o.i; if (!done.has(id)) { done.add(id); meet(o.i, t.i); } } on.push(t); } }
  // who can see it, from where, and how big is it on the screen from there?
  const found = [];
  for (const o of pairs.values()) { o.spots.sort((p, q) => q[7] - p[7]); let best = null;
    for (const [x, y, z, nx, ny, nz, gap, area] of o.spots.slice(0, 10)) { const c = [];
      for (const e of s.views) { const m = R.show[e[3]]; if (!m[o.a] || !m[o.b]) continue; const dx = e[0] - x, dy = e[1] - y, dz = e[2] - z, d = Math.hypot(dx, dy, dz), cos = Math.abs(dx * nx + dy * ny + dz * nz) / d; if (cos < 0.03 || gap / cos > unit(d) * STEPS) continue; const px = Math.min(o.area, area * 4) * cos * (PIXELS / d) ** 2; if (px >= SEEN) c.push([px, e, dx / d, dy / d, dz / d, d, cos]); }
      if (!c.length) continue; c.sort((p, q) => q[0] - p[0]); const some = c.slice(0, 16); for (let k = 0; k < 24 && c.length > 16; k++) some.push(c[16 + Math.floor(rnd() * (c.length - 16))]);
      for (const [px, e, dx, dy, dz, d, cos] of some) { if (best && px <= best.px) continue; const t = (gap + 0.0001) / cos; const free = (g) => { const a = dx + g, b = dy + g * 0.6, c = dz - g, l = Math.hypot(a, b, c); return !R.cast(e[3], x + dx * t, y + dy * t, z + dz * t, a / l, b / l, c / l, d - t, true); }; if (free(0) && (free(0.004) || free(-0.004))) best = { px, eye: e, at: [x, y, z], gap, d }; } }
    if (best) found.push({ ...best, a: T[o.a], b: T[o.b], area: o.area }); }
  return found;
}

// ---------------------------------------------------------------- 2. holes
function holes(s, R) {
  const T = s.things, found = [], out = (e, dx, dy, dz) => { const thru = []; return !R.cast(e[3], e[0], e[1], e[2], dx, dy, dz, 1e9, false, thru) && !(thru.some((g) => SKY.test(T[g].name))); };
  // a line that slips exactly between two triangles that meet is not a hole: of eight lines within the same pixel, at least one more must get out
  const look = (e, dx, dy, dz, at) => { if (!out(e, dx, dy, dz)) return; for (let k = 0; k < 8; k++) if (out(e, dx + Math.cos(k * 0.785) * 0.4 / PIXELS, dy + Math.sin(k * 0.785) * 0.4 / PIXELS, dz + Math.cos(k * 0.785 + 1) * 0.4 / PIXELS)) { found.push({ eye: e, dir: [dx, dy, dz], at }); return; } };
  const G = Math.PI * (3 - Math.sqrt(5)); let turn = 0; for (const e of s.views) { turn += 0.7; for (let k = 0, m = 300; k < m; k++) { const y = 1 - 2 * (k + rnd()) / m, r = Math.sqrt(1 - y * y); look(e, Math.cos(G * k + turn) * r, y, Math.sin(G * k + turn) * r, null); } }
  // a narrow slit is easily missed that way, but it always runs along the edge of something: look just past every edge
  edges(s, R, look); return found;
}
/** Lines of sight that pass 1.5 mm beside every edge there is. */
function edges(s, R, look) {
  const v = s.v, T = s.things, seen = new Set(), cells = new Map(); for (const e of s.views) { const k = `${Math.floor(e[0] / 4)},${Math.floor(e[1] / 4)},${Math.floor(e[2] / 4)}`; if (!cells.has(k)) cells.set(k, []); cells.get(k).push(e); }
  const around = (x, y, z) => { const l = []; for (let a = -2; a <= 2; a++) for (let b = -1; b <= 1; b++) for (let c = -2; c <= 2; c++) { const q = cells.get(`${Math.floor(x / 4) + a},${Math.floor(y / 4) + b},${Math.floor(z / 4) + c}`); if (q) l.push(q); } return l; };
  for (let i = 0; i < v.length / 9; i++) { if (T[R.of[i]].clear) continue; for (let e = 0; e < 3; e++) { const p = i * 9 + e * 3, q = i * 9 + ((e + 1) % 3) * 3, r = i * 9 + ((e + 2) % 3) * 3, ex = v[q] - v[p], ey = v[q + 1] - v[p + 1], ez = v[q + 2] - v[p + 2], l = Math.hypot(ex, ey, ez); if (l < 0.25) continue;
    const mx = (v[p] + v[q]) / 2, my = (v[p + 1] + v[q + 1]) / 2, mz = (v[p + 2] + v[q + 2]) / 2, id = `${Math.round(mx * 200)},${Math.round(my * 200)},${Math.round(mz * 200)}`; if (seen.has(id)) continue; seen.add(id);
    const f = ((v[r] - v[p]) * ex + (v[r + 1] - v[p + 1]) * ey + (v[r + 2] - v[p + 2]) * ez) / (l * l), wx = v[p] + ex * f - v[r], wy = v[p + 1] + ey * f - v[r + 1], wz = v[p + 2] + ez * f - v[r + 2], w = Math.hypot(wx, wy, wz); if (w < 1e-6) continue; const pool = around(mx, my, mz); if (!pool.length) continue;
    for (let k = 0, m = Math.min(24, 4 + Math.ceil(l * 6)); k < m; k++) { const c = pool[Math.floor(rnd() * pool.length)], eye = c[Math.floor(rnd() * c.length)]; if (!R.show[eye[3]][R.of[i]]) continue; const g = 0.02 + 0.96 * rnd(), off = 0.0015 / w, x = v[p] + ex * g + wx * off, y = v[p + 1] + ey * g + wy * off, z = v[p + 2] + ez * g + wz * off, dx = x - eye[0], dy = y - eye[1], dz = z - eye[2], d = Math.hypot(dx, dy, dz); look(eye, dx / d, dy / d, dz / d, [x, y, z, T[R.of[i]].name]); } } }
}

/** Which things are drawn for someone at a place: as at the nearest place that was written down. */
function near(s) {
  const cells = new Map(); for (const e of s.views) { const k = [e[0], e[1], e[2]].map((x) => Math.floor(x / 2)).join(); if (!cells.has(k)) cells.set(k, []); cells.get(k).push(e); }
  return (x, y, z) => { let b = s.views[0], d = 1e9; for (let i = 0; i < 27; i++) for (const e of cells.get([Math.floor(x / 2) + i % 3 - 1, Math.floor(y / 2) + Math.floor(i / 3) % 3 - 1, Math.floor(z / 2) + Math.floor(i / 9) - 1].join()) ?? []) { const q = Math.abs(e[0] - x) + Math.abs(e[1] - y) * 4 + Math.abs(e[2] - z); if (q < d) { d = q; b = e; } } return b[3]; };
}

// ---------------------------------------------------------------- 3. nose against the wall
/** The shortest way from an eye that touches a wall to anything solid. The picture's corners are the farthest part of the near plane. */
function closest(s, R) {
  let least = { d: Infinity }; const l = s.touching, kind = near(s);
  for (let i = 0; i < l.length; i += 5 * 3) { const [x, y, z, ax, az] = l.slice(i, i + 5), k = kind(x, y, z), a = Math.atan2(az, ax); for (let q = -3; q <= 3; q++) for (let u = -3; u <= 3; u++) { const t = a + q * 0.35, p = u * 0.3, h = R.cast(k, x, y, z, Math.cos(t) * Math.cos(p), Math.sin(p), Math.sin(t) * Math.cos(p), 1); if (h && h[1] < least.d) least = { d: h[1], at: [x, y, z], what: s.things[R.of[h[0]]].name }; } }
  // at the top of a jump: whatever is above. Lamps and leaves are too small to stop anybody.
  for (let i = 0; i < s.jumps.length; i += 4) { const [x, y, z, up] = s.jumps.slice(i, i + 4), k = s.views[i / 4][3]; for (let q = 0; q < 17; q++) { const a = q * Math.PI / 4, p = q === 16 ? Math.PI / 2 : q < 8 ? 0.6 : 1.1, h = R.cast(k, x, y + up - 0.05, z, Math.cos(a) * Math.cos(p) + 1e-6, Math.sin(p), Math.sin(a) * Math.cos(p) + 1e-6, 1); if (h && h[1] < least.d && !LOOSE.test(s.things[R.of[h[0]]].name)) least = { d: h[1], at: [x, y + up, z], what: s.things[R.of[h[0]]].name }; } }
  return least;
}

// ---------------------------------------------------------------- 4. the body
const HEIGHTS = [0.07, 0.15, 0.3, 0.5, 0.75, 1, 1.25, 1.5, 1.65];
/** Things that reach into where the visitor's body can be, and places where it stops in front of nothing. */
function body(s, R) {
  const through = [], unseen = [], T = s.things, l = s.touching, kind = near(s), stand = s.jumps.length / 4;
  const scan = (x, y, z, k) => { for (const h of HEIGHTS) for (let q = 0; q < 16; q++) { const a = q * Math.PI / 8, H = R.cast(k, x, y + h, z, Math.cos(a), 1e-4, Math.sin(a), DEEP); if (H && !MOVES.test(T[R.of[H[0]]].name)) { through.push({ eye: [x, y, z], at: [x + Math.cos(a) * H[1], y + h, z + Math.sin(a) * H[1], T[R.of[H[0]]].name] }); return; } } };
  for (let i = 0; i < stand; i++) { const e = s.views[i]; scan(e[0], e[1] - s.eye, e[2], e[3]); }
  for (let i = 0; i < l.length; i += 5) { const [x, ey, z] = l.slice(i, i + 3), y = ey - s.eye, k = kind(x, ey, z); scan(x, y, z, k); let m = 9;
    for (const h of HEIGHTS) for (let q = 0; q < 24; q++) { const a = q * Math.PI / 12, thru = [], H = R.cast(k, x, y + h, z, Math.cos(a), 1e-4, Math.sin(a), 3, false, thru); if (thru.some((g) => /glass/.test(T[g].look))) m = 0; if (H) m = Math.min(m, H[1]); }
    if (m > FAR) unseen.push({ eye: [x, y, z], at: [x, y, z, 'nothing'], m }); }
  return { through, unseen };
}

// ---------------------------------------------------------------- 5. slits into what should stay hidden
/** The building in cubes of 10 cm. Air is what one gets to from where people stand through openings of 30 cm or more. What is neither air nor
 *  filled is hidden: a line of sight that gets into a large hidden space through something narrower than 8 cm has found a slit. */
function slits(s, R) {
  const H = 0.1, v = s.v, T = s.things, lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (let i = 0; i < v.length; i++) { const a = i % 3; if (v[i] < lo[a]) lo[a] = v[i]; if (v[i] > hi[a]) hi[a] = v[i]; } for (let a = 0; a < 3; a++) { lo[a] -= 0.35; hi[a] += 0.35; }
  const [nx, ny, nz] = lo.map((l, a) => Math.ceil((hi[a] - l) / H)), n = nx * ny * nz, id = (x, y, z) => Math.floor((x - lo[0]) / H) + nx * (Math.floor((y - lo[1]) / H) + ny * Math.floor((z - lo[2]) / H)), full = new Uint8Array(n), wide = (from) => { let A = from; for (const d of [1, nx, nx * ny]) { const B = new Uint8Array(n); for (let i = d; i < n - d; i++) B[i] = A[i] | A[i - d] | A[i + d]; A = B; } return A; };
  for (let i = 0; i < v.length / 9; i++) { const t = T[R.of[i]]; if ((t.clear && t.look !== 'portal') || VEIL.test(t.name)) continue; const p = i * 9, a = [0, 1, 2].map((q) => v[p + 3 + q] - v[p + q]), b = [0, 1, 2].map((q) => v[p + 6 + q] - v[p + q]), m = Math.max(1, Math.ceil(Math.hypot(...a) / 0.06)), k = Math.max(1, Math.ceil(Math.hypot(...b) / 0.06));
    for (let x = 0; x <= m; x++) for (let y = 0; y <= k; y++) { let u = x / m, w = y / k; if (u + w > 1) { if (u + w > 1 + 1 / m + 1 / k) break; const c = u + w; u /= c; w /= c; } full[id(v[p] + a[0] * u + b[0] * w, v[p + 1] + a[1] * u + b[1] * w, v[p + 2] + a[2] * u + b[2] * w)] = 1; } }
  const tight = wide(full), steps = [1, -1, nx, -nx, nx * ny, -nx * ny], stack = []; let air = new Uint8Array(n); for (const e of s.views) { const i = id(e[0], e[1], e[2]); if (!tight[i] && !air[i]) { air[i] = 1; stack.push(i); } }
  while (stack.length) { const i = stack.pop(); for (const d of steps) { const j = i + d; if (j < 0 || j >= n || air[j] || tight[j]) continue; air[j] = 1; stack.push(j); } } air = wide(air);
  const part = new Int32Array(n), size = [0]; for (let i = 0; i < n; i++) { if (full[i] || air[i] || part[i]) continue; const c = size.length; let m = 0; part[i] = c; stack.push(i); while (stack.length) { const k = stack.pop(); m++; for (const d of steps) { const j = k + d; if (j < 0 || j >= n || full[j] || air[j] || part[j]) continue; part[j] = c; stack.push(j); } } size.push(m * H ** 3); }
  const found = [], into = (e, dx, dy, dz) => { const h = R.cast(e[3], e[0], e[1], e[2], dx, dy, dz, 40); if (!h) return null; let run = 0, at = 0, c = 0; for (let t = 0.15; t < h[1] - 0.05; t += 0.05) { const q = part[id(e[0] + dx * t, e[1] + dy * t, e[2] + dz * t)]; if (q && size[q] > HOLLOW) { if (!run) { at = t; c = q; } run += 0.05; if (run > 0.25) return { h, at, c }; } else run = 0; } return null; };
  const look = (e, dx, dy, dz, name) => { const o = into(e, dx, dy, dz); if (!o) return; const { h, at, c } = o, thru = []; let more = 0; for (let k = 0; k < 8 && !more; k++) if (into(e, dx + Math.cos(k * 0.785) * 0.5 / PIXELS, dy + Math.sin(k * 0.785) * 0.5 / PIXELS, dz + Math.cos(k * 0.785 + 1) * 0.5 / PIXELS)) more = 1; if (!more) return;      // as with holes: not the hairline where two triangles meet
    R.cast(e[3], e[0], e[1], e[2], dx, dy, dz, at + 0.2, false, thru); if (thru.some((g) => /glass/.test(T[g].look))) return;      // a shop window: what stands behind it may have a back
    // how wide is the opening? Look 4 cm to either side of it
    const l = Math.hypot(dx, dz) || 1e-6, ux = -dz / l, uz = dx / l, wx = -dy * uz, wy = dx * uz - dz * ux, wz = dy * ux; for (let k = 0; k < 4; k++) { const a = k * Math.PI / 4, both = [-1, 1].every((g) => { const o = g * 0.04 / at, x = dx + (ux * Math.cos(a) + wx * Math.sin(a)) * o, y = dy + wy * Math.sin(a) * o, z = dz + (uz * Math.cos(a) + wz * Math.sin(a)) * o, m = Math.hypot(x, y, z), b = R.cast(e[3], e[0], e[1], e[2], x / m, y / m, z / m, at + 0.12); return b; }); if (both) { const p = [e[0] + dx * at, e[1] + dy * at, e[2] + dz * at]; found.push({ eye: e, at: [...p, `${name}, into ${size[c].toFixed(1)} m³ in front of ${T[R.of[h[0]]].name}`], px: 0 }); return; } } };
  edges(s, R, (e, dx, dy, dz, at) => look(e, dx, dy, dz, at[3])); return found;
}

// ---------------------------------------------------------------- 6. a room's roof above its shopfront
function roofs(s, R) {
  const found = [], T = s.things; for (let i = 0; i < s.jumps.length / 4; i++) { const e = s.views[i]; for (let k = 0; k < 240; k++) { const a = rnd() * Math.PI * 2, y = 0.02 + rnd() * 0.75, r = Math.sqrt(1 - y * y), thru = [], h = R.cast(e[3], e[0], e[1], e[2], Math.cos(a) * r, y, Math.sin(a) * r, 40, false, thru); if (!h || T[R.of[h[0]]].name.startsWith('Hall')) continue; thru.length = 0; R.cast(e[3], e[0], e[1], e[2], Math.cos(a) * r, y, Math.sin(a) * r, h[1] - 0.01, false, thru); if (thru.some((g) => /roof_bay/.test(T[g].name))) found.push({ eye: e, at: [e[0] + Math.cos(a) * r * h[1], e[1] + y * h[1], e[2] + Math.sin(a) * r * h[1], T[R.of[h[0]]].name] }); } }
  return found;
}

// ----------------------------------------------------------------
const f2 = (l) => l.slice(0, 3).map((x) => x.toFixed(2)).join(' '), GODOT = process.env.GODOT ?? 'godot'; let failed = 0; const say = (ok, name, extra = '') => { if (!ok) failed++; console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${extra !== '' ? '  ' + extra : ''}`); };
const dir = process.env.KEEP ?? fs.mkdtempSync(path.join(os.tmpdir(), 'mall-geometry-'));
if (!process.env.KEEP || !fs.existsSync(path.join(dir, 'open.json'))) { const r = spawnSync(GODOT, ['--headless', '--path', path.join(ROOT, 'room'), '--script', path.join(ROOT, 'tests/geometry.gd'), '--', dist, arcade, dir, ...skip].map((x) => x.replaceAll('\\', '/')), { encoding: 'utf8', timeout: 600000 }), bad = (r.stdout + r.stderr).split('\n').filter((l) => /SCRIPT ERROR|Parse Error|could not be opened|MultiMesh/.test(l)); say(!r.error && r.status === 0 && !bad.length && fs.existsSync(path.join(dir, 'open.json')), 'the mall is built without a screen', r.error?.message ?? bad.slice(0, 3).join(' | ')); }
for (const state of ['doors', 'open', 'lift-between-floors', 'lift-upstairs']) {
  if (!fs.existsSync(path.join(dir, state + '.json'))) break; const s = load(dir, state); if (state.startsWith('lift')) for (const k of ['views', 'low']) s[k] = s[k].filter((e) => s.lifts.some((l) => Math.hypot(e[0] - l[0], e[2] - l[2]) < 14));      // the rest is as before
  const R = rays(s), what = { doors: 'before the rooms are there', open: 'with every room open', 'lift-between-floors': 'with the lift under way', 'lift-upstairs': 'with the lift upstairs' }[state];
  if (state === 'open') say(!s.missing.length, 'every room could be loaded', s.missing.length ? 'missing: ' + s.missing.join(', ') : skip.length ? 'left out: ' + skip.join(', ') : '');
  const groups = new Map(); const all = { ...s, views: s.views.concat(s.low ?? []) };      // also with the eyes of someone crouching
  for (const o of flashing(all, R)) { if (/[/]body$/.test(o.a.name) && /[/]body$/.test(o.b.name)) { console.log(`note a game's own cabinet flashes: ${o.a.look} and ${o.b.look}, at ${f2(o.at)}`); continue; } const [a, b] = [o.a, o.b].map((t) => `${t.name} (${t.look})`).sort(), k = `${a}  and  ${b}`, g = groups.get(k); if (!g) groups.set(k, { ...o, times: 1 }); else { g.times++; if (o.px > g.px) Object.assign(g, o); } }
  const l = [...groups].sort((a, b) => b[1].px - a[1].px); say(!l.length, `nothing flashes ${what}`, l.length ? `${l.length} kinds` : ''); for (const [k, g] of l.slice(0, ALL ? 1e9 : 25)) console.log(`       ${k}\n           ${g.times} times, up to ${Math.round(g.px)} pixels, ${(g.gap * 1000).toFixed(2)} mm apart, at ${f2(g.at)}, seen from ${f2(g.eye)}`);
  const gaps = new Map(); for (const o of holes(all, R)) { const p = o.at ?? o.eye, k = o.at ? `beside ${o.at[3]}` : 'at large'; const c = `${k} ${p.slice(0, 3).map((x) => Math.round(x / 1.5)).join(',')}`, g = gaps.get(c); if (!g) gaps.set(c, { ...o, k, times: 1 }); else g.times++; }
  const h = [...gaps.values()].sort((a, b) => b.times - a.times); say(!h.length, `no holes ${what}`, h.length ? `${h.length} places` : ''); for (const g of h.slice(0, ALL ? 1e9 : 25)) console.log(`       ${g.k}${g.at ? ', at ' + f2(g.at) : ''}: ${g.times} times, from ${f2(g.eye)} looking ${f2(g.dir)}`);
  if (state === 'open') { const c = closest(s, R), corner = Math.hypot(1, Math.tan(Math.PI * 68 / 360), Math.tan(Math.PI * 68 / 360) * 16 / 9); say(c.d > s.near * corner, 'the camera never looks through a wall, or a ceiling in a jump', `nearest ${(c.d * 100).toFixed(1)} cm (${c.what}, at ${f2(c.at)}), needed ${(s.near * corner * 100).toFixed(1)} cm`);
    const list = (l, name) => { const g = new Map(); for (const o of l) { const k = `${o.at[3]} ${o.at.slice(0, 3).map((x) => Math.round(x / 2)).join()}`, q = g.get(k); if (q) q.times++; else g.set(k, { ...o, times: 1 }); } const all = [...g.values()].sort((a, b) => b.times - a.times); say(!all.length, name, all.length ? `${all.length} places` : ''); for (const o of all.slice(0, ALL ? 1e9 : 25)) console.log(`       ${o.at[3]}, at ${f2(o.at)}: ${o.times} times, from ${f2(o.eye)}${o.m ? `, nothing for ${o.m.toFixed(2)} m` : ''}`); };
    const b = body(s, R); list(b.through, 'nothing one sees can be walked through'); list(b.unseen, 'nothing unseen is in the way'); list(s.stuck.map((p) => ({ eye: p, at: [...p, 'an escalator'] })), 'nothing stands in the way on the escalators'); list(s.lost.map((p) => ({ eye: p, at: [...p, 'the ground ends'] })), 'no way leads out of the building, not even jumping'); list((s.trapped ?? []).map((p) => ({ eye: p, at: [...p, 'no way back'] })), 'wherever one lands, over a railing too, there is a way back');
    list(slits(all, R).filter((o) => !SIDES.test(o.at[3])), 'no slits into hidden spaces'); list(roofs(s, R), 'no room shows above its shopfront'); }
}
if (!process.env.KEEP) fs.rmSync(dir, { recursive: true, force: true, maxRetries: 5 }); console.log(failed ? `${failed} failed` : 'all good'); process.exit(failed ? 1 : 0);
