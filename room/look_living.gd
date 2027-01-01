extends Node3D
## Plants, seats, lounges and the entry: the models in parts/living, where its placements.json says. Many of a kind are drawn at once, and
## simpler ones stand in for those far away. What one can bump into is made here too, from the same places, in plain shapes.

const Build := preload("res://kit/build.gd")
const Shapes := preload("res://shapes.gd")
const Walkout := preload("res://parts/living/walkout.gd")
const DIR := "res://parts/living/"
const NEAR := 13.0                    # from here on the simpler ones
const FLAT := ["fir", "aspen", "undergrowth", "kilim", "round_rug", "clearing", "glade", "bracken", "boulder", "birch", "pine", "spruce"]      # cast no shadow
const WOODS := ["fir", "aspen", "undergrowth", "bracken", "boulder", "birch", "pine", "spruce", "clearing", "glade"]
const LEFT_OUT := ["directory2", "directory3"]      # the hall has two of its own

class Group:                          # everything of one zone: the ground floor's hall, a terrace, a lounge, the entry
	var node: Node3D; var frame := Transform3D.IDENTITY; var kinds := []; var woods := []; var floor_ := 1; var first := 0; var place := ""; var back := []; var room := false; var half := 0.0; var lamps: Array[OmniLight3D] = []

var m: Node3D
var shapes := {}                      # name -> Mesh
var groups: Array[Group] = []
var places := {}
var ambience: RefCounted              # the maker's own: leaves in the air, the fire, shades and panes for every hour
var _last := Vector3(INF, 0, 0)
var _finer := Vector3(INF, 0, 0)

func build(mall: Node3D) -> void:
	m = mall; name = "Living"; m.add_child(self); places = JSON.parse_string(FileAccess.get_file_as_string(DIR + "placements.json")); var kit: Node = (load(DIR + "living.glb") as PackedScene).instantiate()
	for n: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		shapes[str(n.name)] = n.mesh
	ambience = load(DIR + "ambience.gd").new(); ambience.bind(shapes)
	for mesh: Mesh in shapes.values(): for i in mesh.get_surface_count(): var s := mesh.surface_get_material(i) as StandardMaterial3D; if s: Shapes.even(s)
	kit.free(); var blocked: Array[PackedVector2Array] = []; var outer := []; for i in range(1, 19): outer.append(m.tile(i).back_b)
	for p: Array in [outer] + m.C.extensions.values(): blocked.append(Geometry2D.offset_polygon(m._flat(p), 3.0 if p != outer else 1.6)[0])
	var lockers: Transform3D = m.frame(m.tile(int(m.P.lockers.tiles[0]))); for q: Array in [["strelitzia", -3.45, -1.45, 0.4], ["fern", 3.55, -1.35, 1.9]]: var at: Vector3 = lockers * Vector3(q[1], 0, q[2]); places.ground.append([q[0], at.x, 0.0, at.z, q[3], 1])      # in front of the first lockers, behind the windows
	_group("ground", Transform3D.IDENTITY, 1, 0, blocked)
	for f in range(2, m.N + 1): _group("terrace%d" % f, Transform3D(Basis.IDENTITY, Vector3(0, (f - 1) * m.UP, 0)), f, 0, blocked)
	_group("entry", m.frame(m.tile(int(m.P.entry.tiles[0]))), 1, int(m.P.entry.tiles[0]), blocked)
	for f in range(1, m.N + 1): for i: float in m.P.lounge.by_floor.get(str(f), []): _group("lounge%d" % f, m.frame(m.tile(int(i)), f), f, int(i), blocked)
	refresh(m.host.walker.global_position, true)

func _group(key: String, fr: Transform3D, f: int, tile_: int, blocked: Array[PackedVector2Array]) -> void:
	if not places.has(key): return
	var g := Group.new(); g.node = Node3D.new(); g.node.name = key; add_child(g.node); g.frame = fr; g.floor_ = f; g.first = tile_; g.room = tile_ > 0; groups.append(g); var by := {}
	if g.room: g.place = m.sight.key_of("entry" if key == "entry" else "lounge", f, tile_); var t_: Dictionary = m.tile(tile_); g.back = [[Vector2(t_.back_a[0], t_.back_a[1]), Vector2(t_.back_b[0], t_.back_b[1])]]; g.half = absf(m.reach(fr, tile_, tile_, -float(m.DEEP))[0])
	for r: Array in places[key]:
		var size: Vector3 = Vector3(r[5][0], r[5][1], r[5][2]) if r[5] is Array else Vector3.ONE * float(r[5]); var t := fr * Transform3D(Basis(Vector3.UP, r[4]) * Basis.from_scale(size), Vector3(r[1], r[2], r[3])); var id: String = r[0]
		if id in LEFT_OUT: continue
		if id == "spear1" and key.begins_with("lounge"):      # not beside the fire, where one walks by, but by the wall before the booths: 2.5 m stay free
			for b: Array in places[key]: if b[0] == "booth" and signf(b[1]) == signf(r[1]): t.origin = fr * Vector3(b[1] + signf(r[1]) * 0.35, 0, -11.95); break
		if id in WOODS and not id in ["clearing", "glade"] and blocked.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(Vector2(t.origin.x, t.origin.z), p)): continue      # a tree of this room's view would stand in another room
		if id == "slider": _slider(t, fr, signf(r[1])); continue
		if key == "entry": Walkout.solid(m, fr, id, t, size)
		by.get_or_add(id, []).append(t); _solid(id, t, size.x); _use(id, t)
	for id: String in by:
		var far := shapes.has(id + "_far")
		for simple: bool in ([false, true] if far else [false]):
			var n := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = shapes[id + ("_far" if simple else "")] if not id in ["clearing", "glade"] else _cut(shapes[id], by[id][0]); mm.instance_count = by[id].size(); n.multimesh = mm; n.name = id + ("_far" if simple else ""); g.node.add_child(n)
			for i in by[id].size(): mm.set_instance_transform(i, by[id][i])
			if simple or id in FLAT: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else: n.set_meta("casts", true)
			if id in WOODS: g.woods.append(n)
			if far: g.kinds.append([mm, by[id], simple, n])
	if key.begins_with("lounge"): _lamp(g, Vector3(0, 0.71, -11.16), 1.24, 3.7); _lamp(g, Vector3(0, 3.45, -5.75), 0.35, 8.0); _lamp(g, Vector3(0, 3.15, -12.55), 0.45, 7.9, true)      # as the maker lit them; the last only at night
	if key.begins_with("lounge"): for x: float in [-1.0, 1.0]: _lamp(g, Vector3(3.47 * x, 1.55, -5.28), 0.64, 4.8, true); _lamp(g, Vector3(1.83 * x, 1.49, -18.62), 0.53, 5.2, true)
	if key == "entry": _lamp(g, Vector3(0, 3.79, -12.7), 0.51, 8.0); _lamp(g, Vector3(0, 3.34, -5.1), 0.33, 7.0); _lamp(g, Vector3(0, 3.51, -17.27), 0.68, 9.3, true)

## The ground outside, without what would lie in a room that goes on behind its tile: its hills would stand in there. What lies across such a
## room's wall is cut into smaller and smaller pieces.
func _cut(mesh: Mesh, t: Transform3D) -> Mesh:
	var out := ArrayMesh.new(); var rooms: Array = m.C.extensions.values().map(func(p: Array) -> PackedVector2Array: return m._flat(p))
	var within := func(v: Vector3) -> bool: var w := t * v; return rooms.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(Vector2(w.x, w.z), p))
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var from: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var keep := PackedInt32Array(); var todo := []
		for k in range(0, from.size(), 3): todo.append([from[k], from[k + 1], from[k + 2], 0])
		while not todo.is_empty():
			var f: Array = todo.pop_back(); var q: Array = [v[f[0]], v[f[1]], v[f[2]]]; var mid: Vector3 = (q[0] + q[1] + q[2]) / 3.0; var in_it: int = [q[0], q[1], q[2], mid, (q[0] + q[1]) * 0.5, (q[1] + q[2]) * 0.5, (q[2] + q[0]) * 0.5].filter(within).size()
			if in_it == 0: keep.append_array([f[0], f[1], f[2]])
			if in_it == 0 or in_it == 7 or f[3] >= 5: continue
			var half := []; for e in 3: var x: int = f[e]; var y: int = f[(e + 1) % 3]; half.append(v.size()); v.append((v[x] + v[y]) * 0.5); n.append((n[x] + n[y]).normalized()); uv.append((uv[x] + uv[y]) * 0.5); c.append(c[x].lerp(c[y], 0.5))
			for g: Array in [[f[0], half[0], half[2]], [half[0], f[1], half[1]], [half[2], half[1], f[2]], [half[0], half[1], half[2]]]: todo.append(g + [int(f[3]) + 1])
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = n; b[Mesh.ARRAY_TEX_UV] = uv; b[Mesh.ARRAY_COLOR] = c; b[Mesh.ARRAY_INDEX] = keep; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); out.surface_set_material(i, mesh.surface_get_material(i))
	return out

func _lamp(g: Group, p: Vector3, strength: float, reach: float, only_at_night := false) -> void:
	var l := OmniLight3D.new(); l.position = g.frame * p; l.omni_range = reach; l.light_color = Color("ffbe7e"); l.light_energy = strength; l.omni_attenuation = 0.75; l.light_specular = 0.2; g.node.add_child(l); g.lamps.append(l); l.set_meta("power", strength); l.set_meta("night", only_at_night)

## The glass doors slide apart for whoever comes near; mall.gd moves them.
func _slider(t: Transform3D, fr: Transform3D, side: float) -> void:
	var n := MeshInstance3D.new(); n.mesh = shapes["slider"]; n.name = "Slider"; add_child(n); n.transform = t; m.doors.append([n, n.position, fr.basis * Vector3(side * 1.786, 0, 0)])

# ---------------------------------------------------------------- for shops/things.gd

const SEATS := {"bench": [[-0.4, 0.4], 0.44, 0.06, "Bench"], "sofa": [[-0.75, 0.0, 0.75], 0.46, 0.08, "Sofa"], "loveseat": [[-0.42, 0.42], 0.46, 0.08, "Sofa"], "reader": [[0.0], 0.48, 0.05, "Armchair"], "booth": [[-0.42, 0.42], 0.48, 0.0, "Booth"], "cafe_fjord": [[0.0], 0.46, 0.0, "Chair"], "cafe_amber": [[0.0], 0.46, 0.0, "Chair"], "cafe_oat": [[0.0], 0.46, 0.0, "Chair"]}
var _seats: Array = []                # [where, places on it, words] for host.add_seat()
var _bins: Array = []
func seats() -> Array: return _seats
func spots_of(_id: String) -> Array: return _bins

func _use(id: String, t: Transform3D) -> void:
	var at := Transform3D(t.basis.orthonormalized(), t.origin); var kind := id.rstrip("0123456789")
	if kind == "waste": _bins.append(at.origin)
	if kind == "island": for k in 6: var a := k * TAU / 6.0; _seats.append([at * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * (1.42 if id == "island0" else 1.58)), [Vector3(0, 0.45, 0)], {"title": "Seat", "reach": 2.2}])
	if SEATS.has(kind): var s: Array = SEATS[kind]; _seats.append([at, s[0].map(func(x: float) -> Vector3: return Vector3(x, s[1], s[2])), {"title": s[3], "reach": 2.3}])

# ---------------------------------------------------------------- what one bumps into

func _solid(id: String, t: Transform3D, size: float) -> void:
	var at := Transform3D(t.basis.orthonormalized(), t.origin); var box := func(p: Vector3, s: Vector3) -> void: m.stop(at * Transform3D(Basis.IDENTITY, p), s)
	if size < 0.5: return              # a little pot on a table
	match id.rstrip("0123456789"):
		"cafe_fjord", "cafe_amber", "cafe_oat": box.call(Vector3(0, 0.41, 0), Vector3(0.52, 0.82, 0.52))
		"bistro": Build.post(m.solid, t.origin, 0.45, 0.75)
		"bench": box.call(Vector3(0, 0.22, 0), Vector3(1.5, 0.44, 0.55)); box.call(Vector3(0, 0.42, -0.23), Vector3(1.5, 0.84, 0.09))
		"trough": box.call(Vector3(0, 0.42, 0), Vector3(1.75, 0.84, 0.5))
		"lily", "spear", "calathea": Build.post(m.solid, t.origin, 0.32, 0.95)
		"sofa", "loveseat": var w := 2.4 if id == "sofa" else 2.2; box.call(Vector3(0, 0.23, 0), Vector3(w, 0.46, 0.92)); box.call(Vector3(0, 0.46, -0.36), Vector3(w, 0.92, 0.2))
		"reader": box.call(Vector3(0, 0.24, 0), Vector3(0.9, 0.48, 0.86)); box.call(Vector3(0, 0.46, -0.32), Vector3(0.9, 0.92, 0.2))
		"booth": box.call(Vector3(0, 0.24, 0), Vector3(1.73, 0.48, 0.7)); box.call(Vector3(0, 0.62, -0.3), Vector3(1.73, 1.24, 0.12))
		"coffee": box.call(Vector3(0, 0.21, 0), Vector3(1.24, 0.42, 0.66))
		"lamp": Build.post(m.solid, t.origin, 0.16, 1.6)
		"island": Build.post(m.solid, t.origin, 1.75 if id == "island0" else 1.95, 0.45); Build.post(m.solid, t.origin, 1.09 if id == "island0" else 1.21, 0.75)
		"piano": box.call(Vector3(0, 0.67, 0), Vector3(1.6, 1.35, 0.66)); box.call(Vector3(0, 0.24, 0.85), Vector3(0.6, 0.48, 0.36))
		"waste": Build.post(m.solid, t.origin, 0.3, 0.79)
		"strelitzia", "fern": Build.post(m.solid, t.origin, 0.49, 1.1)
		"bloom": if t.origin.y - m.UP * roundf(t.origin.y / m.UP) < 0.1: Build.post(m.solid, t.origin, 0.3, 0.6)
		"fig", "areca", "olive": Build.post(m.solid, t.origin, 0.14, 2.2)
		"hearth": m.stop(at * Transform3D(Basis.IDENTITY, Vector3(0, float(m.CLEAR) * 0.5, 0)), Vector3(3.0, m.CLEAR, 0.9))

# ---------------------------------------------------------------- only what can be seen, and only as fine as it can be seen

func refresh(eye: Vector3, all := false) -> void:
	if not all and eye.distance_squared_to(_last) < 0.0025: return
	_last = eye; var fine := all or eye.distance_squared_to(_finer) > 0.16; if fine: _finer = eye
	for g in groups:
		if g.room:
			var p := g.frame.affine_inverse() * eye; var inside: bool = m.sight.at(eye) == g.place; var show_: bool = m.sight.sees(g.place, eye); m.sight.show(g.node, show_)
			var out: bool = show_ and m.sight.sees(g.place, eye, g.back)      # the trees outside: only where one can look right through the room
			for n: Node3D in g.woods: m.sight.show(n, out)
			for l in g.lamps: l.visible = (inside or p.length() < 24.0) and l.light_energy > 0.01
			if not show_: continue
		if not fine: continue      # the near and the far models change places only every 40 cm
		for k: Array in g.kinds:
			var mm: MultiMesh = k[0]; var n := 0
			for t: Transform3D in k[1]: if (eye.distance_squared_to(t.origin) > NEAR * NEAR) == k[2]: mm.set_instance_transform(n, t); n += 1
			mm.visible_instance_count = n; k[3].visible = n > 0

## Its windows show the same hall as all other glass does.
func reflect(shared: RefCounted) -> void:
	if ambience.windows.is_empty(): return
	var pane: ShaderMaterial = shared.pane(2, ambience.windows[0].albedo_texture)
	for mesh: Mesh in shapes.values():
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) in ambience.windows: mesh.surface_set_material(i, pane)

## The same hour as the hall's.
func set_hour(h: float) -> void:
	ambience.hour = h; var night: float = 1.0 - ambience.daylight; for g in groups: for l in g.lamps: l.light_energy = float(l.get_meta("power")) * (1.0 + 0.72 * night) * (night if l.get_meta("night") else 1.0)
	refresh(m.host.walker.cam.global_position, true)

func shadows(on: bool) -> void:
	for n: MultiMeshInstance3D in find_children("*", "MultiMeshInstance3D", true, false):
		if n.has_meta("casts"): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(_dt: float) -> void: refresh(m.host.walker.cam.global_position)
