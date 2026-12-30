extends SceneTree
## Only for tests/geometry.mjs, never part of a pack. Builds the whole mall without a screen, with every room loaded, and
## writes down what can be seen (triangles in world space) and where a visitor can stand. The other file does the thinking.
##   godot --headless --path room --script <here> -- <dist> <arcade dist> <folder to write to> [shops to leave out]

const GRID := 0.5
const WORLDS := 7                    # chests in the storeroom while it is checked

var out := ""
var host: Node3D
var lifts: Array[Node] = []
var ways := {}                       # where the capsule fits, by [x, y, z] in steps of the grid
var probe := PhysicsShapeQueryParameters3D.new()
var high := 1.7                      # of the visitor, from the walker itself
var jumps := PackedFloat32Array()    # places to stand, and how far up a jump goes there: x, y, z, metres
var lost: Array = []                 # places from which one falls out of the building
var stuck: Array = []                # places on an escalator where something is in the way
var perches: Array[Vector3] = []     # and where one can only stand after a jump, or a fall over a railing
var low: Array = []                  # where eyes can be when crouching: x, y, z
var trapped: Array = []              # those from which there is no way back

func _init() -> void: _run.call_deferred()

func _json(p: String) -> Variant: return JSON.parse_string(FileAccess.get_file_as_string(p))
func _wait(secs: float) -> void: await create_timer(secs).timeout

func _run() -> void:
	var missing: Variant = await _build()
	if missing == null: return
	_write("open", missing); if lifts.is_empty(): quit(); return
	for l in lifts: l.ride()
	await _wait(3.0); _write("lift between floors"); await _wait(4.5); _write("lift upstairs"); quit()

## The whole mall with every room in it. Returns the ones that aren't there, or null if something went wrong.
func _build() -> Variant:
	var a := OS.get_cmdline_user_args(); var dist := a[0]; out = a[2]
	var script := GDScript.new(); script.source_code = "extends \"res://main.gd\"\nvar given := {}\nfunc start() -> void:\n\tdata = given\n\tsuper()\n"; script.reload()
	host = script.new(); host.given = _json(dist + "/mall.json"); root.add_child(host); await _wait(0.3); lifts = host.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return "cab" in n and n.has_method("ride"))
	_write("doors")                  # nothing has been fetched yet: every room's doorway still shows how far it is
	var missing: PackedStringArray = []
	for s: Dictionary in host.data.shops:
		if s.room == "" or s.soon or a.slice(3).has(s.id): continue
		var at: String = (a[1] if s.room == "arcade" else dist + "/" + s.room); if not FileAccess.file_exists(at + "/room.json"): missing.append(s.id); continue
		var info: Dictionary = _json(at + "/room.json"); var d: Dictionary = _json(at + "/" + str(info.data)); d.merge({"base": "", "open_front": true}, true)
		if s.id == "gallery": d.exhibits = ["one", "two"]
		var f: Node3D = host.hall.fronts[s.id]
		if info.get("own", false): var room: Node3D = load(str(info.script)).new(); host.add_zone(room, f.room_at(), d); f.open_up(room); for o: Node3D in host.hall.others.get(str(s.id), []): o.open_up(room)      # straight from room/, so it needn't be exported first
		else: host.pack_arrived(s.id, at + "/" + str(info.pack), JSON.stringify({"script": info.script, "data": d}))
		if "boxes" in host.zones[-1]: _boxes(host.zones[-1], at)
		if f.shut != null: printerr("The room for %s could not be opened" % s.id); quit(1); return null
		if s.id == "worlds":
			var zone: Node3D = host.zones[-1]; var list: Array = []
			for i in WORLDS: list.append({"id": "w%d" % i, "name": "World %d" % i, "bytes": 1e8, "changed": "2025-01-02", "version": "1.21", "running": i == 1})
			for x: Dictionary in d.get("special", []): list.append({"id": x.id, "name": "%s (The first one)" % x.id, "bytes": 1e8, "changed": "2025-01-02", "running": false})
			zone._raise(list)
		if s.id == "horses":         # a block in place of each finished horse: the real ones have 100,000 triangles
			var zone: Node3D = host.zones[-1]; zone.begun = true; var block := BoxMesh.new(); block.size = Vector3(1.0, 0.7, 0.6); var shape := SurfaceTool.new(); shape.begin(Mesh.PRIMITIVE_TRIANGLES); shape.append_from(block, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.35, 0))); var mesh := shape.commit()
			for x: Variant in zone.stands: if x.horse.get("model"): zone.place(x, mesh); x.state = 3
			for i in 2: zone.pads[i].shape.mesh = mesh; zone.pads[i].wait.visible = false; zone.pads[i].shown = zone._find(str(zone.pairs[0][["left", "right"][i]])); zone._tell(zone.pads[i])
		if s.id == "gallery":        # one exhibit open, one closed
			var pictures: Array = []; for i in 5: pictures.append({"id": "p%d" % i, "title": "Picture %d" % i, "text": "Some words about it. ".repeat(4), "width": 1600, "height": 1000 + 300 * (i % 3)})
			host.zones[-1]._open("one", {"title": "An exhibit", "artist": "Someone", "credit": "By someone", "source": "https://example.com", "source_label": "Source", "text": "Words. ".repeat(60), "pictures": pictures})
	await _wait(1.6); return missing

## The arcade fetches each game's own cabinet in the browser. Here they come straight from its folder.
func _boxes(room: Node3D, at: String) -> void:
	while not room.boxes.is_empty():
		var b: Dictionary = room.boxes.pop_back(); var bytes := FileAccess.get_file_as_bytes(at + "/" + str(b.url)); if bytes.is_empty(): printerr("%s could not be opened" % b.url)
		room._arrived(b, room._model(bytes) if not bytes.is_empty() else null)

# ---------------------------------------------------------------- where people can be

func _fits(p: Vector3) -> bool: probe.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, high * 0.5 + 0.05, 0)); return host.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty()
func _ground(p: Vector3) -> bool: return not host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -0.2, 0), 0xFFFFFFFF, [host.walker.get_rid()])).is_empty()

func _spread(from: Vector3) -> void:
	var g := Vector3(snappedf(from.x, GRID), from.y, snappedf(from.z, GRID)); if ways.has(g) or not _fits(g) or not _ground(g): return
	var todo: Array[Vector3] = [g]; ways[g] = true
	while not todo.is_empty():
		var p: Vector3 = todo.pop_back()
		for d: Vector3 in [Vector3(GRID, 0, 0), Vector3(-GRID, 0, 0), Vector3(0, 0, GRID), Vector3(0, 0, -GRID)]:
			var q := p + d
			if not ways.has(q) and _fits(q) and _fits(p + d * 0.5) and _ground(q): ways[q] = true; todo.append(q)

## Everywhere one can walk to from the start, by lift and by escalator (any floor that carries, see kit/walker.gd). Nothing here knows
## where shops, lifts or escalators are, so a new order or a new room needs no changes.
func _eyes() -> Array[Vector3]:
	var s: CapsuleShape3D = (host.walker.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D).shape.duplicate(); high = s.height; probe.shape = s; probe.exclude = [host.walker.get_rid()]; ways = {}; stuck.clear(); var eyes: Array[Vector3] = []; var up := Vector3(0, host.walker.EYE, 0)
	_spread(host.home_spot.origin * Vector3(1, 0, 1))
	for b: Node in host.find_children("*", "StaticBody3D", true, false):
		if not b.has_meta("carry"): continue
		var long: Vector3 = ((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size; var n := ceili(long.z)
		for i in n + 1:
			var on: Vector3 = b.global_transform * Vector3(0, long.y * 0.5, (float(i) / n - 0.5) * long.z); eyes.append(on + up); if not _fits(on + Vector3(0, 0.2, 0)): stuck.append([on.x, on.y, on.z])
		for e: float in [-0.5, 0.5]:                                                       # and the floors at both its ends
			for more: float in [0.5, 1.0, 1.5]: var p: Vector3 = b.global_transform * Vector3(0, long.y * 0.5, e * long.z + signf(e) * more); _spread(Vector3(p.x, snappedf(p.y, 0.1), p.z))
	for l in lifts:
		for x: float in [-0.4, 0.4]: for z: float in [-0.5, 0.5]: eyes.append(l.cab.global_position + Vector3(x, 0, z) + up)
	for p: Vector3 in ways: eyes.append(p + up)
	_leap(eyes, up); _crouched(); return eyes

## Crouching: the same floor with the eyes lower, and whatever one gets to only that way.
func _crouched() -> void:
	low.clear(); var s: CapsuleShape3D = probe.shape; var tall := high; var standing := ways; var eye: float = host.walker.LOW - host.walker.HIGH + host.walker.EYE
	s.height = host.walker.LOW; high = s.height; ways = {}; var from: Array = standing.keys(); for p: Vector3 in from: _spread(p)
	for p: Vector3 in ways: if not standing.has(p) or (roundi(p.x / GRID) + roundi(p.z / GRID) * 2) % 3 == 0: low.append(p + Vector3(0, eye, 0))
	print("crouching: %d places one can't get to standing" % ways.keys().filter(func(p: Vector3) -> bool: return not standing.has(p)).size()); ways = standing; s.height = tall; high = tall

## A jump: from everywhere one can stand, straight up as far as it goes, and then on through the air to wherever that leads. Counts a
## little more than the walker can really do, so what isn't found here can't be reached.
const AIR := 0.25
var _free := {}
func _spot(c: Vector3i) -> Vector3: return Vector3(c.x * GRID, c.y * AIR, c.z * GRID)
func _airy(c: Vector3i) -> bool:
	if not _free.has(c): _free[c] = _fits(_spot(c))
	return _free[c]
func _leap(eyes: Array[Vector3], up: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state; var most: float = host.walker.JUMP * host.walker.JUMP / host.walker.GRAVITY * 0.5; jumps.clear(); lost.clear(); perches.clear()
	for e in eyes.duplicate():
		var p: Vector3 = e - up; probe.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, high * 0.5 + 0.05, 0)); probe.motion = Vector3(0, most, 0); var rise := space.cast_motion(probe)[0] * most; probe.motion = Vector3.ZERO; jumps.append_array([e.x, e.y, e.z, rise + 0.05])
		if rise > 0.3 and (roundi(p.x / GRID) + roundi(p.z / GRID)) % 2 == 0: eyes.append(e + Vector3(0, rise, 0))
	var best := {}; var todo: Array[Vector3i] = []; _free.clear()
	for p: Vector3 in ways: var c := Vector3i(roundi(p.x / GRID), ceili(p.y / AIR - 0.01), roundi(p.z / GRID)); best[c] = p.y + most + AIR; todo.append(c)
	while not todo.is_empty():
		var c: Vector3i = todo.pop_back(); var p: Vector3 = _spot(c); var apex: float = best[c]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -40, 0), 0xFFFFFFFF, [host.walker.get_rid()]))
		if hit.is_empty(): lost.append([p.x, p.y, p.z]); continue
		if p.y - hit.position.y < AIR + 0.02:
			if p.y + most > apex: apex = p.y + most; best[c] = apex
			if not ways.has(Vector3(p.x, snappedf(hit.position.y, 0.1), p.z)) and perches.size() < 4000: perches.append(Vector3(p.x, p.y, p.z))
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
			var q := c + d
			if q.y * AIR > apex or best.get(q, -INF) >= apex or not _airy(q): continue
			best[q] = apex; todo.append(q)
	for i in perches.size(): if i % 3 == 0: eyes.append(perches[i] + up)
	_ways_back(most)

## From wherever one lands, there must be a way back to where people walk: by walking, jumping and falling.
func _ways_back(most: float) -> void:
	trapped.clear(); var good := {}; var home := {}
	for p: Vector3 in ways: home[Vector3i(roundi(p.x / GRID), ceili(p.y / AIR - 0.01), roundi(p.z / GRID))] = true
	for perch in perches:
		var from := Vector3i(roundi(perch.x / GRID), roundi(perch.y / AIR), roundi(perch.z / GRID)); if good.has(from): continue
		var best := {from: perch.y + most}; var todo: Array[Vector3i] = [from]; var out_ := false
		while not todo.is_empty() and not out_:
			var c: Vector3i = todo.pop_back(); var apex: float = best[c]; if home.has(c) or good.has(c): out_ = true; break
			for d: Vector3i in [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, -1, 0)]:
				var q := c + d; if q.y * AIR > apex or best.has(q) or not _airy(q): continue
				best[q] = apex; todo.append(q)
			if best.size() > 60000: out_ = true
		if out_: good[from] = true
		else: trapped.append([perch.x, perch.y, perch.z])

## As close to walls as the capsule goes: eyes there must not see through the wall (see "near" in kit/walker.gd).
func _touching() -> PackedFloat32Array:
	var l := PackedFloat32Array(); var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
	for p: Vector3 in ways:
		for i in 8:
			var d := Vector3(0.75, 0, 0).rotated(Vector3.UP, TAU * i / 8.0); probe.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.9, 0)); probe.motion = d; var k := space.cast_motion(probe); probe.motion = Vector3.ZERO
			if k[0] > 0.999: continue
			var q := p + d * k[0]; probe.shape.radius = 0.295; var ok := _fits(q); probe.shape.radius = 0.3; if not ok or _fits(q + d.normalized() * 0.04): continue      # what one already touches doesn't stop such a move, and it must really be blocked
			var e := q + Vector3(0, host.walker.EYE, 0); l.append_array([e.x, e.y, e.z, d.x, d.z])
	return l

# ---------------------------------------------------------------- what can be seen

func _name(n: Node) -> String:
	var parts: PackedStringArray = []; var x := n
	while x and x != host:
		if x.scene_file_path != "": parts.append(x.scene_file_path.get_file().get_basename())
		elif x is Label3D: parts.append("\"%s\"" % x.text.replace("
", " ").left(24))
		elif host.zones.has(x): parts.append(str(x.name))
		elif "shop" in x and "deep" in x: parts.append("front of " + str(x.shop.get("id", "an empty unit")))
		elif x == n: parts.append("steps" if n is MultiMeshInstance3D else str(n.name) if n.mesh is ArrayMesh else str(n.mesh.get_class()).trim_suffix("Mesh").to_lower())
		x = x.get_parent()
	parts.reverse(); return "/".join(parts)

func _look(m: Material) -> Array:     # [is it see-through, does it look the same everywhere, its name]
	if m is ShaderMaterial: var code: String = m.shader.code; return [code.contains("ALPHA =") or code.contains("blend_add"), "", m.shader.resource_path.get_file().get_basename()]
	if m is StandardMaterial3D: var clear: bool = m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX; return [clear, "" if clear or m.albedo_texture else "%s %d %.2f %.2f" % [m.albedo_color.to_html(), m.shading_mode, m.metallic, m.roughness], "picture" if m.albedo_texture else ("clear " if clear else "") + "#" + m.albedo_color.to_html(false)]
	return [false, "none", "none"]

func _write(state: String, missing: PackedStringArray = []) -> void:
	var things: Array[Dictionary] = []; var nodes: Array[Node3D] = []; var data := PackedFloat32Array(); var sky := -1
	for n: Node in host.find_children("*", "GeometryInstance3D", true, false):
		var parts: Array = []; var at: Array[Transform3D] = [n.global_transform]
		if n is MeshInstance3D:
			if n.mesh is SphereMesh and (n.mesh as SphereMesh).radius > 40.0: continue          # the sky: what you see through a hole
			for i in n.mesh.get_surface_count(): parts.append([n.mesh.surface_get_arrays(i), n.get_active_material(i), n.mesh.surface_get_material(i)])
		elif n is Label3D: parts.append([_flat(n), null, null])
		elif n is MultiMeshInstance3D:
			if not n.has_meta("at"): printerr("%s: without a screen Godot forgets where a MultiMesh's copies are, so give it the metadata \"at\": a function from a copy's number to its Transform3D" % _name(n)); continue
			at.clear(); for i in n.multimesh.instance_count: at.append(n.global_transform * (n.get_meta("at").call(i) as Transform3D))
			for i in n.multimesh.mesh.get_surface_count(): parts.append([n.multimesh.mesh.surface_get_arrays(i), n.multimesh.mesh.surface_get_material(i), null])
		else: continue
		for part: Array in parts:
			var v: PackedVector3Array = part[0][Mesh.ARRAY_VERTEX]; var ix: Variant = part[0][Mesh.ARRAY_INDEX]; var l := [true, "", "lettering"] if n is Label3D else _look(part[1]); if part[2] and part[2].resource_name != "": l[2] = part[2].resource_name.get_slice(".", 0) + " " + l[2]
			for t in at:
				var from := data.size() / 9; var idx: PackedInt32Array = ix if ix is PackedInt32Array else PackedInt32Array(range(v.size()))
				for i in idx: var p := t * v[i]; data.append_array([p.x, p.y, p.z])
				things.append({"name": _name(n), "clear": l[0], "same": l[1], "look": l[2], "from": from, "to": data.size() / 9}); nodes.append(n)
	# rooms far away aren't drawn, so what there is to see depends on where you stand
	var eyes := _eyes(); var kinds := {}; var views: Array = []; var tall := eyes.size(); for e: Vector3 in low: eyes.append(e)
	for e in eyes:
		host.walker.global_position = e - Vector3(0, host.walker.EYE if views.size() < tall else host.walker.LOW - host.walker.HIGH + host.walker.EYE, 0)
		for z: Node3D in host.zones: var q: Vector3 = z.global_transform.affine_inverse() * host.walker.global_position; if z.has_method("watch"): z.watch(q, z.inside(q))
		var bits := PackedByteArray(); bits.resize(nodes.size()); for i in nodes.size(): bits[i] = 1 if nodes[i].is_visible_in_tree() else 0
		var key := bits.hex_encode(); if not kinds.has(key): kinds[key] = kinds.size()
		views.append([snappedf(e.x, 0.001), snappedf(e.y, 0.001), snappedf(e.z, 0.001), kinds[key]])
	var shown: Array = kinds.keys().map(func(k: String) -> Array: return range(nodes.size()).filter(func(i: int) -> bool: return k[i * 2 + 1] == "1"))
	host.hall.watch(Vector3.ZERO, true); var doors: Array = []
	for f in host.hall.get_children(): if "deep" in f and "kind" in f: doors.append({"id": f.shop.get("id", ""), "kind": f.kind, "upper": f.upper, "deep": f.deep, "at": [f.global_position.x, f.global_position.y, f.global_position.z], "out": [f.global_basis.z.x, 0, f.global_basis.z.z]})
	var file := out + "/" + state.replace(" ", "-"); var b := FileAccess.open(file + ".bin", FileAccess.WRITE); b.store_buffer(data.to_byte_array()); b.close()
	var touch := _touching() if state != "doors" else PackedFloat32Array()
	var j := FileAccess.open(file + ".json", FileAccess.WRITE); j.store_string(JSON.stringify({"state": state, "missing": missing, "lifts": lifts.map(func(l: Node3D) -> Array: return [l.global_position.x, l.global_position.y, l.global_position.z]), "near": host.walker.cam.near, "far": host.walker.cam.far, "things": things, "views": views.slice(0, tall), "low": views.slice(tall), "shown": shown, "doors": doors, "touching": Array(touch), "jumps": Array(jumps), "lost": lost.slice(0, 200), "stuck": stuck, "trapped": trapped, "eye": host.walker.EYE, "high": high})); j.close()
	print("%s: %d surfaces, %d triangles, %d places to stand" % [state, things.size(), data.size() / 9, eyes.size()])

func _flat(l: Label3D) -> Array:
	var b := l.get_aabb(); var a := b.position; var c := b.end; var r := []; r.resize(Mesh.ARRAY_MAX)
	r[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(a.x, a.y, 0), Vector3(c.x, a.y, 0), Vector3(c.x, c.y, 0), Vector3(a.x, a.y, 0), Vector3(c.x, c.y, 0), Vector3(a.x, c.y, 0)]); return r
