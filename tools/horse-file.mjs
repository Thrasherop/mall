// Turns a horse's model (.glb) into a .horse file: the same shape, with everything in it already as the room and the page need it, so
// that putting it on the graphics card takes a moment instead of a third of a second. All numbers little-endian:
//   "HRS1", points, indices, bytes of the picture (0: none), 1 if it has paint
//   points x 3 floats: where    points x 3 floats: which way it faces
//   with paint: points x 2 floats: place on the picture, points x 4 floats: colour (sRGB, 0 to 1)
//   indices x 1 whole number (4 bytes)     then the picture, a PNG
import fs from 'node:fs';
const mul = (a, b) => { const o = Array(16).fill(0); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) for (let k = 0; k < 4; k++) o[c * 4 + r] += a[k * 4 + r] * b[c * 4 + k]; return o; }, ONE = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
const local = (n) => { if (n.matrix) return n.matrix; const [x, y, z, w] = n.rotation ?? [0, 0, 0, 1], [a, b, c] = n.scale ?? [1, 1, 1], t = n.translation ?? [0, 0, 0]; return [(1 - 2 * (y * y + z * z)) * a, 2 * (x * y + z * w) * a, 2 * (x * z - y * w) * a, 0, 2 * (x * y - z * w) * b, (1 - 2 * (x * x + z * z)) * b, 2 * (y * z + x * w) * b, 0, 2 * (x * z + y * w) * c, 2 * (y * z - x * w) * c, (1 - 2 * (x * x + y * y)) * c, 0, ...t, 1]; };
const srgb = (v) => v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055, fine = (v, n) => Math.round(v * n) / n;      // rounded to what can be seen, because that packs much better

export function horseFile(file) {
  const b = fs.readFileSync(file); if (b.length < 20 || b.readUInt32LE(0) !== 0x46546c67) throw new Error("it isn't a .glb"); const n = b.readUInt32LE(12), g = JSON.parse(b.subarray(20, 20 + n).toString('utf8')), bin = b.subarray(28 + n);
  const SIZE = { 5121: 1, 5123: 2, 5125: 4, 5126: 4 }, WIDE = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }, get = { 5121: 'readUInt8', 5123: 'readUInt16LE', 5125: 'readUInt32LE', 5126: 'readFloatLE' };
  const read = (i, whole) => { const a = g.accessors[i], v = g.bufferViews[a.bufferView], w = WIDE[a.type], s = SIZE[a.componentType], step = v.byteStride || w * s, from = (v.byteOffset ?? 0) + (a.byteOffset ?? 0), out = new Float64Array(a.count * w), by = !whole && a.normalized ? 1 / (2 ** (8 * s) - 1) : 1; if (!get[a.componentType]) throw new Error('it stores numbers in a way this does not read'); for (let e = 0; e < a.count; e++) for (let k = 0; k < w; k++) out[e * w + k] = bin[get[a.componentType]](from + e * step + k * s) * by; return { out, w, count: a.count }; };
  const P = [], N = [], U = [], C = [], I = []; let paint = true;
  const visit = (i, up) => { const node = g.nodes[i], m = mul(up, local(node));
    for (const p of node.mesh != null ? g.meshes[node.mesh].primitives : []) {
      const at = P.length / 3, pos = read(p.attributes.POSITION), nor = p.attributes.NORMAL != null ? read(p.attributes.NORMAL) : null, col = p.attributes.COLOR_0 != null ? read(p.attributes.COLOR_0) : null, uv = p.attributes.TEXCOORD_0 != null ? read(p.attributes.TEXCOORD_0) : null; if (!nor) throw new Error('it has no normals'); if (!col || !uv) paint = false;
      for (let e = 0; e < pos.count; e++) { const [x, y, z] = pos.out.subarray(e * 3, e * 3 + 3), [a, c, d] = nor.out.subarray(e * 3, e * 3 + 3); for (let r = 0; r < 3; r++) P.push(fine(m[r] * x + m[4 + r] * y + m[8 + r] * z + m[12 + r], 16384)); const q = [0, 1, 2].map((r) => m[r] * a + m[4 + r] * c + m[8 + r] * d), l = Math.hypot(...q) || 1; N.push(...q.map((v) => fine(v / l, 256)));
        if (paint) { U.push(fine(uv.out[e * uv.w], 8192), fine(uv.out[e * uv.w + 1], 8192)); for (let k = 0; k < 3; k++) C.push(Math.round(srgb(col.out[e * col.w + k]) * 255) / 255); C.push(1); } }
      const ix = p.indices != null ? read(p.indices, true).out : Array.from({ length: pos.count }, (_, k) => k); for (const v of ix) I.push(v + at);
    } for (const c of node.children ?? []) visit(c, m); };
  for (const i of g.scenes?.[g.scene ?? 0]?.nodes ?? []) visit(i, ONE); if (!I.length) throw new Error('there is nothing in it');
  const tex = paint ? g.materials?.[0]?.pbrMetallicRoughness?.baseColorTexture : null, img = tex ? g.images[g.textures[tex.index].source] : null; if (img && img.mimeType !== 'image/png') throw new Error('its picture must be a PNG'); const v = img && g.bufferViews[img.bufferView], png = v ? bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength) : Buffer.alloc(0);
  const head = Buffer.alloc(20); head.write('HRS1', 0, 'latin1'); head.writeUInt32LE(P.length / 3, 4); head.writeUInt32LE(I.length, 8); head.writeUInt32LE(png.length, 12); head.writeUInt32LE(paint ? 1 : 0, 16); const raw = (T, a) => { const t = T.from(a); return Buffer.from(t.buffer, t.byteOffset, t.byteLength); };
  return { data: Buffer.concat([head, raw(Float32Array, P), raw(Float32Array, N), ...(paint ? [raw(Float32Array, U), raw(Float32Array, C)] : []), raw(Int32Array, I), png]), triangles: I.length / 3, paint };
}
