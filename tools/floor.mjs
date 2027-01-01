// Where one can put something down in the mall, and which loose things there are: floor.json, for mall-db.
// { zones: { Hall: [[x0, x1, z0, z1, y], …] }, kinds }. The boxes are rough; the room itself knows its furniture.
// New: umbrellas, in the stand's four colours.
const HERE = 'Oval';      // before every zone's name, see room/works/floor.gd
const inside = (poly, z) => { const at = []; poly.forEach((a, i) => { const b = poly[(i + 1) % poly.length]; if (a[1] > z !== b[1] > z) at.push(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])); }); return at.sort((a, b) => a - b); };
export function floorPlan(layout, floors = layout.settings.floors) {
  const c = layout.computed, outer = Object.values(c.tiles).flatMap((t) => [t.back_a, t.back_b]), all = [...outer, ...Object.values(c.extensions).flat()], r = (n) => Math.round(n * 100) / 100, far = (k, f) => r(f(...all.map((p) => p[k])));
  const boxes = [[far(0, Math.min) - 12, far(0, Math.max) + 12, far(1, Math.min) - 12, far(1, Math.max) + 12, 0]];      // the ground floor with everything behind it, and the way in
  const z0 = Math.min(...outer.map((p) => p[1])), z1 = Math.max(...outer.map((p) => p[1])), x0 = Math.min(...outer.map((p) => p[0])), x1 = Math.max(...outer.map((p) => p[0])), step = 1.5;
  for (let f = 2; f <= floors; f++) { const { y, hole } = c.floors[f]; for (let z = z0; z < z1; z += step) { const cut = inside(hole, z + step / 2), y_ = y, row = (a, b) => boxes.push([r(a), r(b), r(z), r(z + step), y_]); if (cut.length < 2) row(x0, x1); else { row(x0, cut[0]); row(cut.at(-1), x1); } } }
  // The shops' rooms, each in its own metres.
  const up = layout.measures.storey.height, rooms = { Library: [[-5, 5, -16.2, 4.8, 0]], Gallery: [[-8, 8, -21, 0.5, 0], [-11.6, 11.6, -41, -20.5, 0]], Worlds: [[-3.7, 3.7, -18.3, 0.5, 0], [-24, 8, -24, 8, 0]], Stables: [[-8.4, 8.4, -34.4, 2.2, 0]], Arcade: [0, up].map((y) => [-13.5, 13.5, -21.4, 1, y]) };
  return { zones: Object.fromEntries(Object.entries({ Hall: boxes, ...rooms }).map(([n, l]) => [HERE + n, l])), kinds: { prize: 6, can: 1, pretzel: 1, umbrella: 4 } };
}
