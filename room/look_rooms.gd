extends Node3D
## The bathrooms (parts/bathrooms), the locker shop, the offices' hallway and the umbrella stand (parts/lockers): what one sees of them, put
## where their own tables say, and plain shapes to bump into in the same places.

const Build := preload("res://kit/build.gd")
const Shapes := preload("res://shapes.gd")
const BATH := "res://parts/bathrooms/"
const LOCK := "res://parts/lockers/"
const FINISHES := ["wood", "marl", "porcelain", "silver", "lamp", "mirror", "reed", "plaster", "enamel", "badge", "dark_metal", "detail"]      # the order the bathrooms' shader knows them in
const SOLID_AS_IT_IS := ["women_shell", "men_shell", "family_shell", "sight_screen", "stall_frame", "accessible_frame"]                       # too many corners for a box
const SOLID_AS_A_BOX := ["partition", "basin", "wc", "urinal", "bin", "privacy_fin"]
const PALETTE: Array[Color] = [Color("c95e45"), Color("efb64b"), Color("287666"), Color("3b5884")]

var m: Node3D
var rooms: Array = []                 # {frame, place: a key of sight.gd, inner, outer}
var paints := {}
var lockers: MultiMesh                # the 120 doors, for when they open
var lockers_at := Transform3D.IDENTITY      # for works/works.gd, which moves things: where the locker shop and the umbrella stand are,
var stand_at := Transform3D.IDENTITY        # and the bathrooms of every floor: {frame, inner, rows: fit.json, many: name of a model -> its MultiMesh}
var baths: Array = []
var _last := Vector3(INF, 0, 0)

func build(mall: Node3D) -> void: m = mall; name = "Rooms"; m.add_child(self); _bathrooms(); _lockers(); _offices(); _umbrellas(); refresh(m.host.walker.global_position)

func _tex(path: String) -> Texture2D: return load(path) if ResourceLoader.exists(path) else load("res://parts/hall/materials/" + path.get_file())      # shared ones lie with the hall
func _surfaces(path: String) -> Array:      # [name of the piece, mesh, where it stands in the model]
	var root: Node = (load(path) as PackedScene).instantiate(); var out := []; var list := root.find_children("*", "MeshInstance3D", true, false); if root is MeshInstance3D: list.append(root)
	for n: MeshInstance3D in list: out.append([str(n.name), n.mesh, n.transform])
	root.free(); return out

func _many(on: Node3D, mesh: Mesh, at: Array, n := "") -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = at.size(); for i in at.size(): mm.set_instance_transform(i, at[i])
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.name = n if n != "" else "Many"; on.add_child(o); return o

func _faces(fr: Transform3D, mesh: Mesh) -> PackedVector3Array: return fr * mesh.get_faces()
func _boxed(at: Transform3D, box: AABB) -> void: m.stop(at.orthonormalized() * Transform3D(Basis.IDENTITY, box.get_center()), Vector3(maxf(box.size.x, 0.05), box.size.y, maxf(box.size.z, 0.05)))

# ---------------------------------------------------------------- bathrooms

func _bathrooms() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(BATH + "fit.json")); var poses: Array[Transform3D] = []; var by := {}; var meshes := {}; var C: Dictionary = m.C.bathrooms; var tiles: Array = m.P.bathrooms.tiles
	for r: Array in rows:
		var t := Transform3D(Basis(Vector3.UP, r[4]).scaled_local(Vector3(r[5], r[6], r[7])), Vector3(r[1], r[2], r[3])); if r[8] >= 0: t = poses[int(r[8])] * t
		by.get_or_add(r[0], []).append(t); poses.append(t)
	for id: String in by: meshes[id] = _one_surface(BATH + id + ".glb")
	for f in range(1, m.N + 1):
		var fr: Transform3D = m.frame(C, f); var paint := ShaderMaterial.new(); paint.shader = load(BATH + "materials/warm.gdshader"); var inner := Node3D.new(); var outer := Node3D.new(); inner.name = "Bathrooms %d" % f; add_child(inner); add_child(outer); inner.transform = fr; outer.transform = fr
		for k: String in FINISHES: if not k in ["mirror", "lamp"]: paint.set_shader_parameter(k, _tex(BATH + "materials/%s.png" % k))
		for k: String in ["bounce", "views"]: paint.set_shader_parameter(k, _tex(BATH + "materials/%s.png" % k))
		paint.set_shader_parameter("room_from_world", fr.affine_inverse()); var solid := PackedVector3Array(); var many := {}
		for id: String in by:
			var drawn := _many(outer if id in ["women_shell", "men_shell", "sight_screen", "pin"] else inner, meshes[id], by[id], id); drawn.material_override = paint; many[id] = drawn.multimesh
			for t: Transform3D in by[id]:
				if id in SOLID_AS_IT_IS: solid.append_array(_faces(fr * t, meshes[id]))
				elif id in SOLID_AS_A_BOX: _boxed(fr * t, _scaled((meshes[id] as Mesh).get_aabb(), t.basis.get_scale()))
				elif id.begins_with("fern"): Build.post(m.solid, (fr * t).origin, 0.26, 0.9)
				elif id == "changing": _boxed(fr * t, AABB(Vector3(-0.56, -0.07, 0), Vector3(1.12, 0.2, 0.68)))
		var turn := MeshInstance3D.new(); turn.mesh = _corners(fr); turn.material_override = paint; turn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; turn.name = "Corners"; outer.add_child(turn)
		baths.append({"frame": fr, "inner": inner, "rows": rows, "many": many}); Shapes.body(m.solid, solid).name = "Bathrooms %d" % f; rooms.append({"frame": fr, "place": m.sight.key_of("bathrooms", f), "inner": inner, "outer": outer})

## Two walls up to the ceiling behind each door, so that one goes in round a full corner and nobody in the hall sees anything of the room.
## In the frame of the wall between both: it leans as the front does, from x to x2, this far behind the front.
const SLOPE := 0.298
func _corners(fr: Transform3D) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var high: float = m.CLEAR; var half := 0.08
	for s: float in [1.0, -1.0]:
		for w: Array in [[-1.85, 1.65, 8.75, true], [-3.3, 0.15, 2.95, false]]:
			var a := Vector3(s * w[1], 0, w[0] + SLOPE * w[1]); var b := Vector3(s * w[2], 0, w[0] + SLOPE * w[2]); var along := (b - a).normalized(); var out := Vector3(-along.z, 0, along.x) * s * -1.0; if out.z < 0.0: out = -out
			for side: float in [1.0, -1.0]:
				var n := out * side; var o := n * half
				for band: Array in [[0.0, 0.12, "silver", 0.0], [0.12, 2.24, "porcelain" if side < 0.0 or not w[3] else "wood", 1.0], [2.24, 2.62, "reed", 1.0], [2.62, 2.8, "wood", 1.0], [2.8, high, "plaster", 1.0]]:
					var out_more := n * (0.03 if band[2] == "wood" and band[0] > 2.0 or band[2] == "silver" else 0.0); _tile(st, a + o + out_more, b + o + out_more, band[0], band[1], n, band[2], band[3])
			var end: Vector3 = a if w[3] else b; var tip: Vector3 = -along if w[3] else along; var e := out * (half + 0.035)      # a post of wood at its free end
			for q: Array in [[end + tip * 0.06 - e, end + tip * 0.06 + e, tip], [end + tip * 0.06 + e, end - tip * 0.14 + e, out], [end + tip * 0.06 - e, end - tip * 0.14 - e, -out]]: _tile(st, q[0], q[1], 0.0, 2.8, q[2], "wood", 1.0); _tile(st, q[0], q[1], 2.8, high, q[2], "plaster", 1.0)
			m.stop(fr * Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), (a + b) * 0.5 + Vector3(0, high * 0.5, 0)), Vector3(a.distance_to(b) + 0.12, high, half * 2.0 + 0.04))
	st.index(); return st.commit()

func _tile(st: SurfaceTool, a: Vector3, b: Vector3, y0: float, y1: float, n: Vector3, what: String, white: float) -> void:
	if (b - a).cross(Vector3.UP).dot(n) < 0.0: var c := a; a = b; b = c
	var long := a.distance_to(b) / 1.2; var up := Vector3.UP; var q := [[a + up * y0, Vector2(0, -y0 / 1.2)], [b + up * y0, Vector2(long, -y0 / 1.2)], [b + up * y1, Vector2(long, -y1 / 1.2)], [a + up * y1, Vector2(0, -y1 / 1.2)]]
	for k: int in [0, 2, 1, 0, 3, 2]: var uv: Vector2 = q[k][1]; st.set_normal(n); st.set_uv(Vector2(uv.y, uv.x) if what == "wood" and y1 - y0 > 1.0 else uv); st.set_uv2(Vector2(FINISHES.find(what), 0)); st.set_color(Color(white, white, white) if white > 0.0 else Color(0.03, 0.03, 0.03)); st.add_vertex(q[k][0])

func _scaled(b: AABB, s: Vector3) -> AABB: return AABB(b.position * s, b.size * s)

## All finishes of a model in one surface: which one it is stands in UV2, and one shader draws them all.
func _one_surface(path: String) -> ArrayMesh:
	var mesh: Mesh = _surfaces(path)[0][1]; var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array(); a[Mesh.ARRAY_NORMAL] = PackedVector3Array(); a[Mesh.ARRAY_TEX_UV] = PackedVector2Array(); a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(); a[Mesh.ARRAY_COLOR] = PackedColorArray(); a[Mesh.ARRAY_INDEX] = PackedInt32Array()
	for i in mesh.get_surface_count():
		var b := mesh.surface_get_arrays(i); var index: PackedInt32Array = b[Mesh.ARRAY_INDEX]; var base: int = a[Mesh.ARRAY_VERTEX].size(); var kind := PackedVector2Array()
		if base > 0: for j in index.size(): index[j] += base
		kind.resize(b[Mesh.ARRAY_VERTEX].size()); kind.fill(Vector2(FINISHES.find(mesh.surface_get_material(i).resource_name), 0)); a[Mesh.ARRAY_TEX_UV2].append_array(kind); a[Mesh.ARRAY_INDEX].append_array(index)
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]: a[k].append_array(b[k])
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out

# ---------------------------------------------------------------- lockers, offices, umbrellas

func _paint(src: Material, model: String, node: String, tint := 0) -> Material:
	var key: String = src.resource_name; var id := key
	if model == "door" and key == "wood": id = "veneer"
	if model == "liner" and key in ["wood", "plaster"]: id += "_lit"
	if node == "Canopy": id += str(tint)
	if paints.has(id): return paints[id]
	var pic: Texture2D = (src as StandardMaterial3D).albedo_texture; var out: Material
	if id in ["numbers", "veneer", "glass", "brass"]:
		var own := ShaderMaterial.new(); own.shader = load(LOCK + "materials/%s.gdshader" % {"glass": "glaze", "brass": "brushed"}.get(id, "leaf")); own.set_shader_parameter("finish", pic); own.set_shader_parameter("enamel", id == "numbers"); out = own
	else:
		var s: StandardMaterial3D = src.duplicate(); s.vertex_color_is_srgb = false; s.emission_enabled = false
		if node == "Canopy": s.albedo_color = PALETTE[tint]
		if key == "lamp": s.albedo_color = Color("ffebc7")
		if key in ["lamp", "printwork"] or id.ends_with("_lit"): s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if key in ["brass", "dark_metal"]: s.metallic = 0.24; s.roughness = 0.31
		if key == "wool": s.roughness = 0.94
		out = Shapes.even(s)
	paints[id] = out; return out

## Several models that never move, as one mesh for every material.
func _fixed(on: Node3D, list: Array) -> void:
	var by := {}
	for l: Array in list:
		for p: Array in _surfaces(LOCK + str(l[0]) + ".glb"):
			for i in (p[1] as Mesh).get_surface_count():
				var mat := _paint((p[1] as Mesh).surface_get_material(i), l[0], p[0], l[2] if l.size() > 2 else 0)
				if not by.has(mat): var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); by[mat] = st
				(by[mat] as SurfaceTool).append_from(p[1], i, (l[1] as Transform3D) * (p[2] as Transform3D))
	for mat: Material in by: var n := MeshInstance3D.new(); n.mesh = (by[mat] as SurfaceTool).commit(); n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; on.add_child(n)

func _dressed(model: String) -> Mesh:
	var p: Array = _surfaces(LOCK + model + ".glb")[0]; var mesh: Mesh = (p[1] as Mesh).duplicate(); for i in mesh.get_surface_count(): mesh.surface_set_material(i, _paint(mesh.surface_get_material(i), model, p[0]))
	return mesh

static func _pose(x: float, y: float, z: float, yaw := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

func _lockers() -> void:
	var i := int(m.P.lockers.tiles[0]); var fr: Transform3D = m.frame(m.tile(i)); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOCK + "placements.json")); var root := Node3D.new(); root.name = "Lockers"; add_child(root); root.transform = fr; lockers_at = fr; var banks := []; var hinges := []
	_fixed(root, [["shop", Transform3D.IDENTITY], ["keypad", _pose(0, 0, -9.57)], ["desk", _pose(4.4, 0, -9.52)], ["bench", _pose(-1.67, 0, -5.3, PI / 2)], ["bench", _pose(1.67, 0, -5.3, PI / 2)]])
	for b: Dictionary in d.banks:
		var t := _pose(b.xyz[0], b.xyz[1], b.xyz[2], b.yaw); banks.append(t); m.stop(fr * t * _pose(0, 1.091, -0.25), Vector3(2.044, 2.182, 0.63))
		for h: Array in d.hinges: hinges.append(t * _pose(h[0], h[1], h[2]))
	_many(root, _dressed("bank"), banks, "Banks"); lockers = MultiMesh.new(); lockers.transform_format = MultiMesh.TRANSFORM_3D; lockers.use_colors = true; lockers.use_custom_data = true; lockers.mesh = _dressed("door"); lockers.instance_count = hinges.size()
	for k in hinges.size(): lockers.set_instance_transform(k, hinges[k]); lockers.set_instance_color(k, Color.WHITE); lockers.set_instance_custom_data(k, Color((k % 8) / 8.0, floorf(k / 8.0) / 16.0, fmod(k * 0.533, 1.0), fmod(k * 0.749, 1.0)))
	var n := MultiMeshInstance3D.new(); n.multimesh = lockers; n.name = "Doors"; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(n)
	for x: float in [-1.67, 1.67]: m.stop(fr * _pose(x, 0.25, -5.3, PI / 2), Vector3(2.24, 0.5, 0.72))
	m.stop(fr * _pose(0, 0.8, -9.57), Vector3(1.676, 1.6, 0.68)); m.stop(fr * _pose(4.4, 0.77, -9.52), Vector3(1.63, 1.54, 0.77)); rooms.append({"frame": fr, "place": m.sight.key_of("lockers", 1), "inner": root, "outer": null})

func _offices() -> void:
	var i := int(m.P.offices.tiles[0]); var fr: Transform3D = m.frame(m.tile(i)); var root := Node3D.new(); root.name = "Offices"; add_child(root); root.transform = fr; _fixed(root, [["office", Transform3D.IDENTITY], ["plant", _pose(-0.925, 0.009, -13.23)]]); Build.post(m.solid, fr * Vector3(-0.925, 0, -13.23), 0.28, 1.0)
	rooms.append({"frame": fr, "place": m.sight.key_of("offices", 1), "inner": root, "outer": null})

func _umbrellas() -> void:
	var i := int(m.P.entry.tiles[0]); var fr: Transform3D = m.frame(m.tile(i)); var r: Array = JSON.parse_string(FileAccess.get_file_as_string(LOCK + "placements.json")).rack; var at := Vector3(r[0], r[1], r[2]); var root := Node3D.new(); root.name = "Umbrellas"; add_child(root); root.transform = fr; stand_at = fr * _pose(at.x, at.y, at.z)
	_fixed(root, [["rack", _pose(at.x, at.y, at.z)]]); m.stop(fr * _pose(at.x, 0.42, at.z), Vector3(1.13, 0.84, 0.44)); rooms.append({"frame": fr, "place": m.sight.key_of("entry", 1), "inner": root, "outer": null})

# ---------------------------------------------------------------- only what can be seen

func refresh(eye: Vector3, all := false) -> void:
	if not all and eye.distance_squared_to(_last) < 0.0025: return
	_last = eye
	for r: Dictionary in rooms:
		var on: bool = m.sight.sees(r.place, eye); m.sight.show(r.inner, on); if r.outer: m.sight.show(r.outer, on)

func _process(_dt: float) -> void: refresh(m.host.walker.cam.global_position)
