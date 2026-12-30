// Where one can put something down: dist/floor.json, for the shared service. It refuses everything outside these boxes.
//   { zones: { Hall: [[x0, x1, z0, z1, y], …] }, kinds: { prize: 6 } }      in each room's own metres; y is the height of the floor
// The boxes are rough: only the room itself knows its furniture, and it doesn't offer a place inside it. They must follow the rooms'
// scripts (room/mall/hall.gd, room/*/…); tests/shared.mjs compares them with the real room.
const UP = 4.6, HALF = 7, EDGE = 3.8, BAY = 8, FAR = 16, LAND = 5, NEAR = 6, WAY = 3.1, WIDE = 1.1;      // WAY: how long the way in through a shopfront is, WIDE: half its width

/** The far end of the hall: the same counting as in hall.gd, build(). */
export function hallEnd(shops, empty) {
  const low = [], high = [];
  for (const pinned of [true, false]) for (const s of shops) if (s.unit > 0 === pinned) for (const f of s.floors) { const l = f === 2 ? high : low; let at = s.unit - 1; if (at < 0) { at = l.indexOf(null); if (at < 0) at = l.length; } for (let w = 0; w < s.wide; w++) { while (l.length <= at + w * 2) l.push(null); l[at + w * 2] = s; } }
  const even = (n) => n + n % 2; return -2 - BAY * Math.max(2, Math.max(even(low.length + empty), even(Math.max(high.length, 2))) / 2) - FAR;
}
export function floorPlan(shops, empty, arcade) {
  const end = hallEnd(shops, empty), way = (...doors) => doors.map((x) => [x - WIDE, x + WIDE, 0, WAY, 0]), rows = (-2 - FAR - end) / BAY;
  // The ways in belong to both the hall and the room behind: which one it is depends on where someone came from.
  const fronts = [0, UP].flatMap((y) => Array.from({ length: rows }, (_, i) => -6 - BAY * i).flatMap((z) => [[-HALF - WAY, -HALF, z - WIDE, z + WIDE, y], [HALF, HALF + WAY, z - WIDE, z + WIDE, y]]));
  const zones = { Hall: [[-HALF, HALF, end, NEAR, 0], [-HALF, -EDGE, end + LAND, NEAR, UP], [EDGE, HALF, end + LAND, NEAR, UP], [-HALF, HALF, end, end + LAND, UP], ...fronts], Library: [[-4.5, 4.5, -60, 0.2, 0], ...way(0)], Gallery: [[-11.3, 11.3, -150, 0.2, 0], ...way(0)], Worlds: [[-3.4, 3.4, -60, 0.2, 0], ...way(0)], Stables: [[-7.4, 7.4, -34.4, 0.2, 0], ...way(-4, 4)] };
  if (arcade) { const { half, deep, doors } = arcade, at = (f) => way(...doors.filter((d) => d.floor === f).map((d) => d.x)); zones.Arcade = [[-half, half, -deep, 0.2, 0], ...at(1), [-half, half, -deep, 1.6, UP], ...at(2).map((b) => [...b.slice(0, 4), UP])]; }
  return { zones, kinds: { prize: 6, can: 1, pretzel: 1 } };
}
