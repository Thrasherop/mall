extends Node3D
## The whole mall as plain shapes, made from layout.json when it starts. No measure of the building is written here: what isn't in the
## layout are only sizes of furniture and stand-ins (chairs, people, trees), which the real models will replace.

const Build := preload("res://kit/build.gd")
const Shapes := preload("res://shapes.gd")
const Escalator := preload("res://escalator.gd")
const Lift := preload("res://lift.gd")
const Rooms := preload("res://rooms.gd")
const HallLook := preload("res://look_hall.gd")
const LivingLook := preload("res://look_living.gd")
const RoomsLook := preload("res://look_rooms.gd")
const ShopsLook := preload("res://look_shops.gd")
const ThingsIn := preload("res://shops/things.gd")
const Sight := preload("res://sight.gd")
const OPEN := 3.6                     # how high the open fronts of the lounges are
const FONT := preload("res://kit/fonts/Righteous-Regular.ttf")
const TINT := {"entry": "cfe0c6", "lockers": "f0cda6", "library": "e6cbae", "horses": "c7dccc", "offices": "d5d5de", "bathrooms": "c5dbea", "gallery": "eccfd6", "lounge": "f0dc9c", "arcade": "d3c4ec", "worlds": "bfdcab", "rent": "deddd7"}
const WHITE := Color("f3f1ec"); const WALL := Color("e6e3dc"); const WOOD := Color("d3bfa0"); const DARK := Color("39423f"); const PANE := Color(0.7, 0.86, 0.9, 0.22); const GREEN := Color("7fae74"); const CEILING := Color("ebe8e1")

var host: Node3D
var L := {}                           # the layout, and its parts: measures, places, computed
var M := {}
var P := {}
var C := {}
var N := 3                            # how many floors
var UP := 6.0
var CLEAR := 5.3
var SLAB := 0.7
var DEEP := 21.0
var HALF := 0.15
var RAIL := 1.14
var plan := {}                        # floor -> tile -> place
var s: Shapes
var solid: Node3D
var spots := {}                       # name -> [where, which way]: for ?at= and the menu
var titles := {}
var rides: Array[Node3D] = []
var lifts: Array[Node3D] = []
var doors: Array = []
var mouth := Vector3.ZERO             # the middle of the glass doors
var rng := RandomNumberGenerator.new()
var hall: RefCounted                  # what one sees of the building, and of the plants and seats
var living: Node3D
var sight: RefCounted                 # what can be seen from where: the only reason to hide anything
var rooms_look: Node3D               # bathrooms, lockers, umbrella stand: works/works.gd needs it
var shops: Node3D
var things: Node3D
var shop_list: Array = []
var fronts := {}                      # by shop: the door of its first tile
var others := {}                      # and of the others

func inside(_p: Vector3) -> bool: return true
func mood() -> Dictionary: return {"sky": Color("d4e6f1"), "ambient": Color("fff9f8"), "energy": 0.7, "sun": 0.275, "fill": 0.115, "sun_color": Color("fff0dc"), "fill_color": Color("ffe3c4")}

func build(h: Node3D, d: Dictionary) -> void:
	host = h; name = "Hall"; shop_list = d.get("shops", []); L = d.layout; M = L.measures; P = L.places; C = L.computed; N = clampi(int(d.get("floors", L.settings.floors)), 2, 3); rng.seed = 7
	UP = M.storey.height; CLEAR = M.storey.clear; SLAB = M.storey.slab; DEEP = M.tile.depth; HALF = M.tile.wall; RAIL = M.railing.height
	var who_is: Dictionary = C.places["%d_floors" % N]
	for f: String in who_is:
		plan[int(f)] = {}
		for t: String in who_is[f]: plan[int(f)][int(t)] = who_is[f][t]
	s = Shapes.new(); solid = Node3D.new(); solid.name = "Solid"; add_child(solid)
	sight = Sight.new(); sight.setup(self); _ground()
	for f in range(1, N + 1): _storey(f)
	_roof(); _escalators(); _lifts(); _hall()
	var rooms := Rooms.new(); rooms.furnish(self)
	_tick("shell and escalators"); hall = HallLook.new(); hall.build(self); s.build(self); _tick("hall"); living = LivingLook.new(); living.build(self); _tick("living"); rooms_look = RoomsLook.new(); rooms_look.build(self); _tick("rooms"); shops = ShopsLook.new(); shops.build(self); _tick("doors"); things = ThingsIn.new(); things.build(self); _tick("things"); _spots()

var took := {}                        # milliseconds, for the tests
var _since := Time.get_ticks_msec()
func _tick(what: String) -> void: took[what] = Time.get_ticks_msec() - _since; _since = Time.get_ticks_msec()

# ---------------------------------------------------------------- helpers

func tile(i: int) -> Dictionary: return C.tiles[str((i - 1 + 18) % 18 + 1)]
func who(f: int, i: int) -> String: return plan[f][(i - 1 + 18) % 18 + 1]
func at(p: Array, y := 0.0) -> Vector3: return Vector3(p[0], y, p[1])
func tint(id: String) -> Color: return Color(TINT.get(id, "dddddd"))
## A place's own frame: x to the right, +z to the hall, on this floor.
func frame(o: Dictionary, f := 1) -> Transform3D: return Transform3D(Basis(Vector3.UP, deg_to_rad(float(o.yaw))), at(o.at, (f - 1) * UP))

## How far a room can go to its left and right, at z in the frame `fr`: up to the walls of its first and last tile.
func reach(fr: Transform3D, first: int, last: int, z: float) -> Array:
	var out := []
	for e: Array in [[first, "a"], [last, "b"]]:
		var own := frame(tile(e[0])); var w: Array = tile(e[0]).walls[e[1]]; var flat := Transform3D(fr.basis, Vector3(fr.origin.x, 0, fr.origin.z)).affine_inverse(); var p := flat * (own * at(w[0])); var q := flat * (own * at(w[1]))
		var x := lerpf(p.x, q.x, (z - p.z) / (q.z - p.z)); out.append(x - signf(x) * HALF * 1.04)
	out.sort(); return out

## A box that also stops people: x0 to x1 and z0 to z1 on the floor of `fr`, from y0 up to y1.
func block(fr: Transform3D, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, col: Color, part: String, without := "", stops := true) -> void:
	var t := fr * Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)); var size := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	s.box(t, size, col, part, false, without)
	if stops: stop(t, size)

func stop(t: Transform3D, size: Vector3) -> void: var b := Build.solid(solid, Vector3.ZERO, size); b.transform = t

func pane(fr: Transform3D, x0: float, x1: float, z: float, y0: float, y1: float, part: String) -> void:
	var t := fr * Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z)); var size := Vector3(absf(x1 - x0), y1 - y0, 0.04)
	s.box(t, size, PANE, part, true); stop(t, size + Vector3(0, 0, 0.06))

## A wall between two points.
func wall(a: Vector3, b: Vector3, thick: float, high: float, col: Color, part: String, without := "tb") -> void:
	var d := b - a; var long := Vector2(d.x, d.z).length()
	if long < 0.01: return
	var t := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (a + b) * 0.5 + Vector3(0, high * 0.5, 0)); s.box(t, Vector3(long, high, thick), col, part, false, without); stop(t, Vector3(long, high, thick))

func word(fr: Transform3D, p: Vector3, t: String, high: float, wide: float, col: Color, turn := 0.0) -> void:
	if not s.on: return
	var l := Build.label(t, FONT, wide, high, col); l.transform = fr * Transform3D(Basis(Vector3.UP, turn), p); l.visibility_range_end = 70.0; add_child(l)

func _flat(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Variant in points: out.append(Vector2(p[0], p[1]))
	return out

## Any flat shape, seen from above or from below.
func level(points: Array, y: float, col: Color, part: String, up: bool) -> void:
	var t := tris(points, y, PackedVector3Array())
	for k in range(0, t.size(), 3): s.fan([t[k], t[k + 1], t[k + 2]], col, part, false, Vector3.UP if up else Vector3.DOWN)
func tris(points: Array, y: float, to: PackedVector3Array) -> PackedVector3Array:
	var flat := _flat(points)
	for k in Geometry2D.triangulate_polygon(flat): to.append(Vector3(flat[k].x, y, flat[k].y))
	return to

## A convex shape with rectangles cut out of it, as convex pieces.
func _without(poly: Array, holes: Array) -> Array:
	var xs: Array[float] = [-1e3, 1e3]; var zs: Array[float] = [-1e3, 1e3]; var out := []; var shape := _flat(poly)
	for r: Rect2 in holes: xs.append_array([r.position.x, r.end.x]); zs.append_array([r.position.y, r.end.y])
	xs.sort(); zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var c := Rect2(xs[i], zs[j], xs[i + 1] - xs[i], zs[j + 1] - zs[j])
			if c.size.x < 0.001 or c.size.y < 0.001 or holes.any(func(r: Rect2) -> bool: return r.has_point(c.get_center())): continue
			for q in Geometry2D.intersect_polygons(shape, PackedVector2Array([c.position, Vector2(c.end.x, c.position.y), c.end, Vector2(c.position.x, c.end.y)])): out.append(Array(q))
	return out

func corners(t: Dictionary) -> Array: return [t.front_a, t.front_b, t.back_b, t.back_a]
func _to(fr: Transform3D, ps: Array) -> Array:
	var b := fr.affine_inverse(); return ps.map(func(p: Variant) -> Vector2: var q := b * Vector3(p[0], fr.origin.y, p[1]); return Vector2(q.x, q.z))
func _from(fr: Transform3D, ps: Array) -> Array:
	return ps.map(func(p: Variant) -> Vector2: var q := fr * Vector3(p[0], 0, p[1]); return Vector2(q.x, q.z))

## The holes in the arcade's upper floor, in its frame.
func arcade_holes() -> Array:
	var out := []
	for t: Dictionary in C.arcade.things:
		if t.get("form", "") in ["ride", "opening"]: var a := Vector2(t.box[0][0], t.box[0][1]); var b := Vector2(t.box[1][0], t.box[1][1]); out.append(Rect2(a.min(b), (b - a).abs()))
	return out

# ---------------------------------------------------------------- floors, walls and fronts

func _ground() -> void:
	stop(Transform3D(Basis.IDENTITY, Vector3(0, -1.0, 0)), Vector3(260, 2.0, 260)); var hall := []
	for i in range(1, 19): hall.append(tile(i).front_b)
	s.fan([Vector3(-130, -0.4, -130), Vector3(130, -0.4, -130), Vector3(130, -0.4, 130), Vector3(-130, -0.4, 130)], Color("a9bf97"), "outside", false, Vector3.UP)

## The outline of half a walkway: along the hole on one side from the entry's end to the lifts', and back along the fronts.
func _half(hole: Array, side: float) -> Array:
	var inner := hole.filter(func(p: Array) -> bool: return p[0] * side > -0.0005); var outer := []; var z: float = tile(1).at[1]
	if side < 0.0: var rest := inner.slice(1); rest.reverse(); inner = [inner[0]] + rest
	for i in range(1, 19): if tile(i).front_b[0] * side > 0.0: outer.append(tile(i).front_b)
	outer.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1]); return inner + [[0.0, -z]] + outer + [[0.0, z]]

func _storey(f: int) -> void:
	var y := (f - 1) * UP; var part := "hall %d" % f; var down := Vector3(0, -SLAB, 0)
	s.on = false
	if f > 1:
		var hole: Array = C.floors[str(f)].hole; var stand := PackedVector3Array()
		for side: float in [1.0, -1.0]: var shape := _half(hole, side); level(shape, y, WOOD, part, true); level(shape, y - SLAB, CEILING, part, false); stand = tris(shape, y, stand); stand = tris(shape, y - SLAB, stand)
		for i in hole.size(): var a := at(hole[i - 1], y); var b := at(hole[i], y); s.quad(a, b, b + down, a + down, WHITE, part); stand.append_array([a, b, b + down, a, b + down, a + down])
		for i in range(1, 19):
			if who(f, i) == "rent": continue
			var pieces := [corners(tile(i))]
			if who(f, i) == "arcade": var fr := frame(C.two_tile_shops.arcade); pieces = _without(_to(fr, pieces[0]), arcade_holes()).map(func(c: Array) -> Array: return _from(fr, c))
			for c: Array in pieces: stand = tris(c, y, stand); stand = tris(c, y - SLAB, stand)
		Shapes.body(solid, stand).name = "Floor %d" % f; _rails(f, hole)
	s.on = true
	for i in range(1, 19): _tile(f, i)

func _tile(f: int, i: int) -> void:
	var t := tile(i); var id := who(f, i); var next := who(f, i + 1); var y := (f - 1) * UP; var part := "%s %d" % [id if id != "rent" else "hall", f]; var fr := frame(t, f); var quad := corners(t)
	# the wall this tile shares with the next one; none inside a shop
	var from := at(t.front_b, y); var end := at(t.back_b, y)
	if id == "bathrooms" and next == id: end = from + (end - from).normalized() * absf(C.bathrooms.family[0][1])
	s.on = false
	if (id != next or id == "bathrooms"): wall(from, end, HALF * 2.0, CLEAR, WALL, part)
	s.on = not id in ["entry", "lounge", "bathrooms", "lockers", "offices", "library", "horses", "arcade", "gallery", "worlds"]      # these come whole, with floor, walls and ceiling
	var a := at(t.back_a, y); var b := at(t.back_b, y); var into := (at(t.at, y) - (a + b) * 0.5).normalized() * HALF
	if id == "rent": wall(a + into, b + into, HALF * 2.0, CLEAR + SLAB, WALL, part, "tb"); _to_let(fr, part); return      # nobody gets in, but the sun must not either
	if id == "arcade":
		var af := frame(C.two_tile_shops.arcade); var whole := [_to(af, quad)]; var cut := _without(whole[0], arcade_holes())
		for c: Array in (cut if f == 2 else whole): level(_from(af, c), y, tint(id), part, true)
		for c: Array in (cut if f == 1 else whole): level(_from(af, c), y + CLEAR, CEILING, part, false)
	else: level(quad, y, tint(id), part, true); level(quad, y + CLEAR, CEILING, part, false)
	if id == "lounge": _window(a + into, b + into, part)
	elif not id in ["entry", "gallery", "horses"]: wall(a + into, b + into, HALF * 2.0, CLEAR + SLAB, WALL, part)
	_front(f, i, id, fr, part)

func _front(f: int, i: int, id: String, fr: Transform3D, part: String) -> void:
	s.on = false
	var w: float = float(C.tile_width) * 0.5; var door := Vector2(M.tile.door[0], M.tile.door[1]); var c := tint(id); var title: String = P[id].name
	match id:
		"bathrooms": title = P.bathrooms.plan.names[P.bathrooms.tiles.find(float(i))]
		"entry": title = "Way out"; door = Vector2(w * 2.0 - 0.3, P.entry.opening_height)
		"lounge": door = Vector2(w * 2.0 - 0.3, OPEN)
		"offices": title = "Corporate offices"; door.x = P.offices.hallway[0]
	var d := door.x * 0.5; block(fr, -w, w, -0.2, 0.0, door.y, CLEAR, c, part, "t")
	if CLEAR - door.y > 1.0: word(fr, Vector3(0, door.y + (CLEAR - door.y) * 0.5 - 0.05, 0.03), title, 0.95, w * 2.0 - 1.2, DARK)
	for x: float in [-1.0, 1.0]:
		if w - d < 0.5: block(fr, x * d, x * w, -0.2, 0.0, 0.0, door.y, c, part, "tb"); continue
		block(fr, x * d, x * (d + 0.18), -0.2, 0.0, 0.0, door.y, c.darkened(0.25), part, "tb"); block(fr, x * (w - 0.3), x * w, -0.2, 0.0, 0.0, door.y, c, part, "tb")
		block(fr, x * (d + 0.18), x * (w - 0.3), -0.18, -0.02, 0.0, 0.4, c.darkened(0.12), part, "b"); pane(fr, x * (d + 0.18), x * (w - 0.3), -0.1, 0.4, door.y, part)
	s.on = true; var key := id if f == 1 and id != "lounge" else "%s%d" % [id, f]
	if not spots.has(key): spots[key] = [fr * Vector3(0, 0.05, 2.6), fr.basis.get_euler().y]; titles[key] = P[id].name if f == 1 else "%s, floor %d" % [P[id].name, f]

func _to_let(fr: Transform3D, part: String) -> void:
	s.on = false
	var w: float = float(C.tile_width) * 0.5; var frame_ := Color("b9b7af"); block(fr, -w, w, -0.2, 0.0, 0.0, CLEAR, tint("rent"), part, "tb"); block(fr, -w + 0.3, w - 0.3, 0.0, 0.06, 0.0, 0.35, frame_, part, "b", false)
	for k in 5: var x := lerpf(-w + 0.3, w - 0.3, k / 4.0); block(fr, x - 0.04, x + 0.04, 0.0, 0.05, 0.35, 3.4, frame_, part, "tb", false)
	block(fr, -w + 0.26, w - 0.26, 0.0, 0.08, 3.4, 3.55, frame_, part, "", false); block(fr, -1.7, 1.7, 0.0, 0.12, 1.3, 2.6, Color("2f5a4b"), part, "", false); word(fr, Vector3(0, 1.95, 0.135), "For Rent", 0.7, 3.0, WHITE); s.on = true

func _window(a: Vector3, b: Vector3, part: String) -> void:
	var d := b - a; var long := d.length(); var fr := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), a); var n := roundi(long / 2.0)
	block(fr, 0, long, -0.1, 0.1, 0.0, 0.45, WALL, part, "b"); block(fr, 0, long, -0.1, 0.1, CLEAR - 0.6, CLEAR + SLAB, WALL, part, "t"); pane(fr, 0, long, 0, 0.45, CLEAR - 0.6, part)
	for k in n + 1: var x := clampf(long * k / n, 0.05, long - 0.05); block(fr, x - 0.05, x + 0.05, -0.07, 0.07, 0.45, CLEAR - 0.6, DARK, part, "tb", false)

## Railings along the hole, open where an escalator or a lift meets the floor.
func _rails(f: int, hole: Array) -> void:
	var y := (f - 1) * UP; var part := "hall %d" % f; var gaps: Array[Rect2] = []; var hw: float = M.escalators.half_width; var shape := _flat(hole); var lw: float = M.lifts.half_width
	for e: Dictionary in C.escalators.flights:
		if int(e.floor) >= N: continue
		var q: Array = e.top if int(e.floor) == f - 1 else e.bottom if int(e.floor) == f else []
		if not q.is_empty(): gaps.append(Rect2(q[0] - 0.05, q[2] - hw, 0.1, hw * 2.0))
	for x: float in M.lifts.x: gaps.append(Rect2(x - lw - 0.1, float(M.lifts.floor_edge_z) - 0.05, lw * 2.0 + 0.2, 0.1))
	for i in hole.size():
		var a := shape[i - 1]; var b := shape[i]; var keep := [[0.0, 1.0]]; var d := b - a; var n := Vector2(-d.y, d.x).normalized()
		for g in gaps:
			var span := _within(a, b, g); var next := []
			if span.is_empty(): continue
			for k: Array in keep:
				if span[0] > k[0]: next.append([k[0], minf(k[1], span[0])])
				if span[1] < k[1]: next.append([maxf(k[0], span[1]), k[1]])
			keep = next.filter(func(k: Array) -> bool: return (k[1] - k[0]) * d.length() > 0.03)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + n * 0.02, shape): n = -n
		for k: Array in keep: var p: Vector2 = a + d * float(k[0]) + n * 0.06; var q: Vector2 = a + d * float(k[1]) + n * 0.06; rail(Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), part)

## Which part of a line lies in a rectangle: [from, to] as shares of it.
func _within(a: Vector2, b: Vector2, g: Rect2) -> Array:
	var lo := 0.0; var hi := 1.0; var d := b - a
	for k in 2:
		if absf(d[k]) < 1e-5:
			if a[k] < g.position[k] or a[k] > g.end[k]: return []
		else: var p := (g.position[k] - a[k]) / d[k]; var q := (g.end[k] - a[k]) / d[k]; lo = maxf(lo, minf(p, q)); hi = minf(hi, maxf(p, q))
	return [lo, hi] if hi > lo else []

func rail(a: Vector3, b: Vector3, part: String) -> void:
	var d := b - a; var long := d.length(); var t := Basis(Vector3.UP, atan2(-d.z, d.x)); var m := (a + b) * 0.5
	if long < 0.02: return
	s.box(Transform3D(t, m + Vector3(0, RAIL * 0.5 + 0.03, 0)), Vector3(long, RAIL - 0.12, 0.02), PANE, part, true); s.box(Transform3D(t, m + Vector3(0, RAIL, 0)), Vector3(long + 0.01, 0.05, 0.07), DARK, part); s.box(Transform3D(t, m + Vector3(0, 0.045, 0)), Vector3(long, 0.09, 0.06), Color("a9b1ae"), part, false, "b")
	stop(Transform3D(t, m + Vector3(0, Build.RAIL * 0.5, 0)), Vector3(long + 0.04, Build.RAIL, 0.1))

func _roof() -> void:
	for i in range(1, 19): level(corners(tile(i)), N * UP, WALL, "roof", true)      # over the shops; the rest of the roof is a model

# ---------------------------------------------------------------- escalators and lifts

func _escalators() -> void:
	var E: Dictionary = M.escalators
	for e: Dictionary in C.escalators.flights:
		if int(e.floor) >= N: continue
		var from := Vector3(e.bottom[0], e.bottom[1], e.bottom[2]); var to := Vector3(e.top[0], e.top[1], e.top[2]); var out := (1.0 if e.bulges_to == "shops" else -1.0) * float(e.side)
		var yaw := -out * PI * 0.5; var left := Vector3(-cos(yaw), 0, sin(yaw)); var turn := 90.0 * signf(left.dot(to - from)); var up: bool = e.goes == "up"      # it sets off across the hall, then turns towards its upper end
		var r := Escalator.new(); r.position = from; r.rotation.y = yaw; r.name = "Escalator %s %s %d" % ["right" if e.side > 0 else "left", e.lane, int(e.floor)]; add_child(r); rides.append(r)
		r.setup(host, {"path": [{"arc": E.radius, "turn": turn}, {"line": E.straight}, {"arc": E.radius, "turn": turn}], "rise": UP, "flat": E.flat_length, "step_half": E.step_half_width, "half": E.half_width, "rail_at": E.handrail_offset, "rail_high": E.handrail_height, "under": E.underside, "newel": E.newel, "speed": E.speed, "up": up, "tint": Color("c5dccb") if up else Color("ecd2bd")})
		if int(e.floor) == 1: _bed(r)

## A box of plants where one would hit one's head on the escalator above. It is as high everywhere, also where the escalator comes down into
## it and nothing grows any more (the plants are "sweep" in parts/living). look_hall.gd shows it.
const BED := 0.5
var beds: Array = []                  # [[left edge, right edge], ...] of each, from its low end to where one can walk under
func _bed(r: Node3D) -> void:
	var n := 60; var under: float = M.escalators.underside; var need: float = float(M.limits.head_room) + under; var w: float = float(M.escalators.half_width) - 0.015; var edge := []
	for k in n + 1:
		var a: float = r.length * k / n
		if r.high(a) < under + 0.02: continue
		edge.append([r.transform * (r.where(a, -w) * Vector3(1, 0, 1)), r.transform * (r.where(a, w) * Vector3(1, 0, 1))])
		if r.high(a) > need: break
	for k in edge.size() - 1: var c: Array = edge[k] + edge[k + 1]; var d: Vector3 = (c[2] + c[3] - c[0] - c[1]) * 0.5; stop(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (c[0] + c[1] + c[2] + c[3]) * 0.25 + Vector3(0, BED * 0.5, 0)), Vector3(d.length() + 0.05, BED, w * 2.0))
	beds.append(edge)

func _lifts() -> void:
	for x: float in M.lifts.x: var l := Lift.new(); l.position = Vector3(x, 0, M.lifts.z); add_child(l); l.setup(host, "lift%d" % (lifts.size() + 1), M.lifts, N, UP, signf(x)); lifts.append(l)
	var z := float(M.lifts.z) + float(M.lifts.half_depth)
	spots["lifts"] = [Vector3(0, 0.05, z + 3.0), 0.0]; titles["lifts"] = "The lifts"

# ---------------------------------------------------------------- what stands in the hall

func _hall() -> void:      # the columns; seats and plants bring their own (look_living.gd)
	for f in range(1, N + 1):
		var y := (f - 1) * UP
		for c: Array in C.columns: Build.post(solid, at(c, y), float(M.columns.radius) + 0.05, CLEAR)
		if f < N: for c: Array in C.landing_columns: Build.post(solid, at(c, y), float(M.landing_columns.radius) + 0.05, CLEAR)
	spots["hall"] = [Vector3(0, 0.05, 21.3), 0.0]; titles["hall"] = "The hall"
	for f in range(2, N + 1): spots["floor%d" % f] = [Vector3(0, (f - 1) * UP + 0.05, -21.5), PI]; titles["floor%d" % f] = "Floor %d" % f

## The time of day for everything: 0 to 24.
func set_hour(h: float) -> void: hall.light(h); living.set_hour(h); things.day(smoothstep(-0.17, 0.47, cos((h - 12.0) * PI / 12.0))); shops.set_hour(h)

## Picked on a directory: straight to that shop's door.
func chosen(id: String) -> void: if fronts.has(id): host.blink(func() -> void: host.outside(id, true))

var _open := 0.0                      # the glass doors: 0 shut, 1 open. They take 2.4 s to open, as real ones do, and wait a moment before they close
var _stay := 0.0
func watch(p: Vector3, _here: bool) -> void:      # the glass doors open for whoever comes near
	var dt := get_process_delta_time(); if p.distance_to(mouth) < 7.0: _stay = 1.5
	else: _stay -= dt
	_open = clampf(_open + (dt / 2.4 if _stay > 0.0 else -dt / 3.4), 0.0, 1.0)
	for d: Array in doors: d[0].position = d[1] + d[2] * smoothstep(0.0, 1.0, _open)

# ---------------------------------------------------------------- where one can start

func _spots() -> void:
	for i in range(1, 19): for f in range(1, N + 1): var t := frame(tile(i), f); spots["t%d-%d" % [i, f]] = [t * Vector3(0, 0.05, 2.6), t.basis.get_euler().y]
	var r: Node3D = rides[0]; spots["escalator"] = [r.to_global(r.where(-1.6)) + Vector3(0, 0.05, 0), r.global_rotation.y]; titles["escalator"] = "An escalator"
	for k: Array in [["stables", "horses"], ["blocks", "worlds"], ["block-by-block", "worlds"], ["lounge", "lounge1"], ["bathroom", "bathrooms"], ["lift", "lifts"], ["elevator", "lifts"], ["entry", "start"], ["locker", "lockers"]]: if spots.has(k[1]) and not (k[0] == "entry" and false): spots[k[0]] = spots[k[1]]
