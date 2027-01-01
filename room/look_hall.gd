extends RefCounted
## What one sees of the building: the models in parts/hall, put where the layout says. Nothing here can be bumped into; that is mall.gd's.
## Everything of one material in one part of the building becomes one mesh.

const Shapes := preload("res://shapes.gd")
const DIR := "res://parts/hall/"
const CASTS := ["floor", "rails", "roof", "posts"]      # the shopfronts stand where the sun never comes
const NO_SHADOW := ["glass", "lamp", "type", "brass", "rent", "ink", "screen", "directory"]
const SOLID := ["plaster", "wood", "stone", "brass", "dark_metal"]      # in the order its surface shader knows them
const INKS := {"arcade": "662651", "gallery": "934d35", "horses": "704532", "lounge": "996538", "worlds": "345164"}      # the sign boards' colours, as in the maker's own test

const OWN_TITLE := ["arcade", "gallery", "horses", "worlds"]      # these have signs of their own (look_shops.gd)

var m: Node3D                         # the mall
var bags := {}                        # [part of the building, material] -> [corners, normals, uv, colours, indices]
var scenes := {}
var paints := {}                      # material name -> Material
var stands: Array[Transform3D] = []   # the two directories
var cycle: Node3D                     # the maker's sun, sky and lamps for every hour of the day
var part := "all"
var print_style := 0

func build(mall: Node3D) -> void:
	m = mall; var L: Dictionary = m.L; var C: Dictionary = m.C; var count := int(m.M.tile.count)
	part = "floor"; _put("ground", Transform3D.IDENTITY); var l: Dictionary = m.M.lifts
	stands = [_at([3.48, 20.11], 0.0, rad_to_deg(-0.37)), _at([float(l.x[1]) + float(l.half_width) + 0.94, l.z], 0.0, -20.0)]
	for t in stands: part = "posts"; _put("directory", t); m.stop(t * Transform3D(Basis.IDENTITY, Vector3(0, 1.25, 0)), Vector3(1.15, 2.5, 0.48))
	for f in range(1, m.N + 1):
		var y: float = (f - 1) * m.UP
		if f > 1: part = "floor"; _put("terrace_%d" % f, _at([0, 0], y)); part = "rails"; _put("rails_%d_of_%d" % [f, m.N], _at([0, 0], y))
		for p: Array in C.columns: part = "posts"; _put("column", _at(p, y))
		if f < m.N: for p: Array in C.landing_columns: part = "posts"; _put("landing_column", _at(p, y))
		for i in range(1, count + 1): _tile(f, i, y)
	for b: Array in m.beds: _bed(b)
	for p: Array in C.extensions.values(): _annexe(p)
	part = "roof"; _put("roof_ring", _at([0, 0], m.N * m.UP)); _put("skylight", _at([0, 0], m.N * m.UP)); _finish()

## The rooms that go on behind the building, as the lounges' windows show them: plain timber with a flat roof, a little outside the room's own walls.
func _annexe(p: Array) -> void:
	part = "posts"; var ring := PackedVector2Array(); for i in range(1, 19): ring.append(Vector2(m.tile(i).back_b[0], m.tile(i).back_b[1]))
	var near := Geometry2D.offset_polygon(ring, 0.6)[0]; var shape: PackedVector2Array = m._flat(p); var mid := Vector2.ZERO; for q in shape: mid += q / shape.size()
	var roof := PackedVector2Array(); var high := float(m.CLEAR) + 0.25
	for i in shape.size():
		var a := shape[i - 1]; var b := shape[i]; var along := (b - a).normalized(); var out := along.orthogonal(); if out.dot((a + b) * 0.5 - mid) < 0.0: out = -out
		if Geometry2D.is_point_in_polygon((a + b) * 0.5, near): roof.append_array([a, b]); continue      # where it joins the building
		if not Geometry2D.is_point_in_polygon(a, near): a -= along * 0.35
		if not Geometry2D.is_point_in_polygon(b, near): b += along * 0.35
		a += out * 0.35; b += out * 0.35; roof.append_array([a, b]); var c := [Vector3(a.x, -0.7, a.y), Vector3(b.x, -0.7, b.y), Vector3(b.x, high, b.y), Vector3(a.x, high, a.y)]; if out.dot(along.orthogonal()) < 0.0: c = [c[1], c[0], c[3], c[2]]
		_face("wood", c, 0.0, a.distance_to(b)); var up := Vector3(0, 0.22, 0); var o := Vector3(out.x, 0, out.y) * 0.06; _face("dark_metal", [c[3] + o, c[2] + o, c[2] + o + up, c[3] + o + up], 0.0, a.distance_to(b))
	m.s.fan(Array(Geometry2D.convex_hull(roof)).slice(1).map(func(q: Vector2) -> Vector3: return Vector3(q.x, high + 0.1, q.y)), Color("4a4f4c"), "outside", false, Vector3.UP)

## A box for plants: wood all round, a stone rim, and soil a little below it, where the plants have their roots.
func _bed(edge: Array) -> void:
	part = "posts"; var up := Vector3(0, m.BED, 0); var rim := 0.09; var soil := Vector3(0, 0.478, 0); var along := 0.0; var n := edge.size()
	var inner := edge.map(func(e: Array) -> Array: var d: Vector3 = (e[1] - e[0]).normalized() * rim; return [e[0] + d, e[1] - d]); var ahead: Vector3 = ((edge[-1][0] + edge[-1][1]) - (edge[-2][0] + edge[-2][1])).normalized() * rim; inner[-1] = [inner[-1][0] - ahead, inner[-1][1] - ahead]
	for k in n - 1:
		var a: Array = edge[k]; var b: Array = edge[k + 1]; var p: Array = inner[k]; var q: Array = inner[k + 1]; var far: float = along + (a[1] as Vector3).distance_to(b[1])
		_face("wood", [a[0], b[0], b[0] + up, a[0] + up], along, far); _face("wood", [b[1], a[1], a[1] + up, b[1] + up], far, along)
		_face("stone", [a[0] + up, b[0] + up, q[0] + up, p[0] + up], along, far); _face("stone", [b[1] + up, a[1] + up, p[1] + up, q[1] + up], far, along); m.s.fan([p[0] + soil, q[0] + soil, q[1] + soil, p[1] + soil], Color("3b2a20"), "hall 1", false, Vector3.UP); along = far
	var l: Array = edge[-1]; var i: Array = inner[-1]; var w: float = (l[0] as Vector3).distance_to(l[1]); _face("wood", [l[0], l[1], l[1] + up, l[0] + up], 0.0, w); _face("stone", [l[0] + up, l[1] + up, i[1] + up, i[0] + up], 0.0, w); var f: Array = edge[0]; _face("wood", [f[1], f[0], f[0] + up, f[1] + up], 0.0, w)

## Four corners, the first two below, seen from the side from which they go round to the right.
func _face(key: String, c: Array, from: float, to: float) -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX); var n: Vector3 = ((c[2] - c[0]) as Vector3).cross(c[1] - c[0]).normalized(); if key == "stone" and n.y < 0.0: n = -n; c = [c[1], c[0], c[3], c[2]]; var x := from; from = to; to = x
	var tint := Color("d9d6d6") if key == "wood" else Color("8a8a8a") if key == "dark_metal" else Color("d9d4cb"); var high: float = (c[3] as Vector3).distance_to(c[0]); a[Mesh.ARRAY_VERTEX] = PackedVector3Array(c); a[Mesh.ARRAY_NORMAL] = PackedVector3Array([n, n, n, n]); a[Mesh.ARRAY_COLOR] = PackedColorArray([tint, tint, tint, tint]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(from, high), Vector2(to, high), Vector2(to, 0), Vector2(from, 0)]); _add(key, a, Transform3D.IDENTITY)

## The building in four quarters and by floor, so that what is behind one's back isn't drawn.
func _side(p: Array, f: int) -> String: return "%s%s %d" % ["n" if p[1] < 0 else "s", "w" if p[0] < 0 else "e", f]
func _at(p: Array, y := 0.0, yaw := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(p[0], y, p[1]))

func _tile(f: int, i: int, y: float) -> void:
	var t: Dictionary = m.tile(i); var id: String = m.who(f, i); var next: String = m.who(f, i + 1); var pose := _at(t.at, y, t.yaw); part = _side(t.at, f)
	if id != next or id == "bathrooms" or id == "rent":
		var a := Vector3(t.front_b[0], y, t.front_b[1]); var d := Vector3(t.back_b[0], y, t.back_b[1]) - a; var long := d.length(); var wall := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), a)
		if id == next and id == "bathrooms": long = absf(m.C.bathrooms.family[0][1])
		if not (id == "rent" and next == "rent"): wall.basis.x *= long / float(m.M.tile.depth); _put("party_wall", wall)      # between two empty tiles nobody can look
	if id == "entry": return
	var wide := id in ["lounge", "rent"]; _put("open_frame" if wide else "frame", pose)
	if id == "rent": print_style = (i + 3 * f + 1 - (2 if i > int(m.M.tile.count) - 2 else 0)) % 8; _put("closed_front", pose); return
	if not wide and id != "horses": _put("office_front" if id == "offices" else "glass_front", pose)
	var title: String = m.P[id].name
	if id == "bathrooms": title = m.P[id].plan.names[m.P[id].tiles.find(float(i))]
	if id != "worlds": _put("open_band" if wide else "sign_band", pose, Color(INKS.get(id, "185643"))); if id == "library": part = "title library"      # until its room brings the sign
	if not id in OWN_TITLE: _title(pose, title, m.OPEN if wide else float(m.M.tile.door[1]))

func _nodes(key: String) -> Array:
	if not scenes.has(key):
		var root: Node = (load(DIR + key + ".glb") as PackedScene).instantiate(); var list := root.find_children("*", "MeshInstance3D", true, false); if root is MeshInstance3D: list.append(root)
		scenes[key] = [root, list]
	return scenes[key][1]

func _put(key: String, pose: Transform3D, ink := Color.WHITE) -> void:
	for n: MeshInstance3D in _nodes(key):
		for i in n.mesh.get_surface_count(): var name_: String = n.mesh.surface_get_material(i).resource_name; _add(name_, n.mesh.surface_get_arrays(i), pose * n.transform, ink if name_ == "ink" else Color.WHITE)

func _add(key: String, a: Array, pose: Transform3D, ink := Color.WHITE) -> void:
	var b: Array = bags.get_or_add([part, key], [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]); var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var base: int = b[0].size()
	if base > 0: for i in index.size(): index[i] += base
	b[4].append_array(index); b[0].append_array(pose * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); b[1].append_array(Transform3D(pose.basis.orthonormalized(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	if key == "screen": for j in uv.size(): uv[j] += Vector2((print_style % 2) * 0.5, floorf(print_style / 2.0) * 0.25)
	if key == "directory" and m.N > 2: for j in uv.size(): uv[j].x += 0.5
	if ink != Color.WHITE: c.fill(ink)
	b[2].append_array(uv); b[3].append_array(c)

## The shop's name on its board: a picture of all names is in the maker's materials.
func _title(pose: Transform3D, text: String, head: float) -> void:
	var names: Array = ["library", "horses", "arcade", "gallery", "worlds", "offices", "lockers", "lounge"].map(func(k: String) -> String: return m.P[k].name) + m.P.bathrooms.plan.names + ["Block landscape"]; var i: int = names.find(text)
	if i < 0: return
	var x := float(i % 2) * 0.5; var y := floorf(i / 2.0) * 336.0 / 2048.0; var w := minf(3.12, float(m.C.tile_width) * 0.38); var a := []; a.resize(Mesh.ARRAY_MAX); var b := Vector3.BACK; var c := Color.WHITE
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-w, 0.82, 0), Vector3(w, 0.82, 0), Vector3(w, -0.82, 0), Vector3(-w, -0.82, 0)]); a[Mesh.ARRAY_NORMAL] = PackedVector3Array([b, b, b, b]); a[Mesh.ARRAY_COLOR] = PackedColorArray([c, c, c, c]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(x, y + 0.016), Vector2(x + 0.5, y + 0.016), Vector2(x + 0.5, y + 0.148), Vector2(x, y + 0.148)]); _add("type", a, pose.translated_local(Vector3(0, (float(m.CLEAR) + head) * 0.5, 0.224)))

func _finish() -> void:
	for k: Array in bags:
		var a := []; a.resize(Mesh.ARRAY_MAX); var b: Array = bags[k]; a[Mesh.ARRAY_VERTEX] = b[0]; a[Mesh.ARRAY_NORMAL] = b[1]; a[Mesh.ARRAY_TEX_UV] = b[2]; a[Mesh.ARRAY_COLOR] = b[3]; a[Mesh.ARRAY_INDEX] = b[4]
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var n := MeshInstance3D.new(); n.name = ("Hall %s %s" % k).validate_node_name(); n.mesh = mesh; n.material_override = paint(k[1])
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if k[1] in NO_SHADOW else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if k[0] in CASTS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.add_child(n)
	for s: Array in scenes.values(): s[0].free()
	scenes.clear(); bags.clear()

# ---------------------------------------------------------------- materials, wired as in the maker's own test

func _tex(n: String) -> Texture2D: return load(DIR + "materials/%s.png" % n)

func paint(key: String) -> Material:
	if paints.has(key): return paints[key]
	var out: Material
	if key in SOLID: var s := ShaderMaterial.new(); s.shader = load(DIR + "materials/surface.gdshader"); s.set_shader_parameter("kind", SOLID.find(key)); s.set_shader_parameter("storey", m.UP); s.set_shader_parameter("joints", true); s.set_shader_parameter("clearance", float(m.CLEAR)); s.set_shader_parameter("finish", _tex("plaster" if key == "brass" else key)); out = s
	elif key == "type": var t := ShaderMaterial.new(); t.shader = load(DIR + "materials/type.gdshader"); t.set_shader_parameter("characters", _tex("names")); out = t
	elif key in ["boards", "ceiling", "glass", "paving"]:
		var s := ShaderMaterial.new(); var pane := key == "glass"; var M: Dictionary = m.M; s.shader = load(DIR + "materials/%s.gdshader" % ("reflection" if pane else "daylight"))
		var with := {"finish": _tex({"ceiling": "plaster", "paving": "stone"}.get(key, key)), "roof": m.N * m.UP, "storey": m.UP, "landings": Vector3(M.landing_columns.x, 0, M.landing_columns.z), "extent": 2.0 * Vector2(float(M.hall.half_x) + 1.0, float(M.hall.half_z) + 1.0)}
		if not pane: with.merge({"furnished": true, "contacts": _tex(("overhead_%d" if key == "ceiling" else "contact_%d") % m.N), "ceiling": key == "ceiling", "stone": key == "paving", "detail_map": _tex("wood"), "pools": _tex("pools"), "spill": _tex("spill"), "stand_a": _foot(0), "stand_b": _foot(1), "occlusion": _tex("soffits" if key == "ceiling" else "bounce"), "opening": Vector2(float(M.hall.half_x) - float(M.roof.inset), float(M.hall.half_z) - float(M.roof.inset))})
		for k: String in with: s.set_shader_parameter(k, with[k])
		out = s
	else:
		var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; s.roughness = 0.67
		if key == "lamp": s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = Color("ffe6bd")
		else:
			s.albedo_texture = _tex("plaster" if key == "ink" else key)
			if key in ["rent", "directory"]: s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if key == "ink": s.roughness = 0.9
		out = Shapes.even(s)
	paints[key] = out; return out

func _foot(i: int) -> Vector4: var t := stands[i]; return Vector4(t.origin.x, t.origin.z, t.basis.x.x, t.basis.x.z)

## Sun, sky and lamps for any hour, 0 to 24: the one value for the time of day.
func light(hour: float) -> void:
	if cycle: cycle.hour = hour; return
	var spare := StandardMaterial3D.new(); for k: String in ["boards", "paving", "ceiling", "glass", "brass", "wood", "plaster", "stone", "dark_metal", "type", "lamp", "rent", "screen", "ink"]: paint(k)
	paints["backdrop"] = spare; cycle = load(DIR + "cycle.gd").new(); m.add_child(cycle); cycle.glints = load(DIR + "glints.gd").new(); m.add_child(cycle.glints); cycle.glints.setup(m.N, m.M); cycle.setup(paints, hour); cycle.reflections.setup(m.N, m.L)
	for k: String in ["boards", "paving", "stone", "brass", "glass"]: cycle.reflections.bind(paint(k))
	var parts := load("res://parts/transport/parts.gd"); parts.init(); parts.glass.shader = load(DIR + "materials/reflection.gdshader"); parts.glass.set_shader_parameter("family", 1); cycle.reflections.bind(parts.glass); m.living.reflect(cycle.reflections)
