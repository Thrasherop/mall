extends RefCounted
## Plain shapes with a colour for every corner, gathered into a few big meshes: one for solid things and one for glass, per part of the mall.

var bags := {}                        # [part, glass] -> {v, n, c, i}
static var _paint := {}
var on := true                        # off while something is built that the models show: then only what stops people is made

## Gives a material the same set of features as all others of its sort. The engine makes a shader for every different set, and each one
## costs a visitor up to a second at the start; what a material looks like stays as it was.
static func even(s: StandardMaterial3D) -> StandardMaterial3D:
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.vertex_color_use_as_albedo = true
	if not s.emission_enabled: s.emission_enabled = true; s.emission = Color.BLACK; s.emission_energy_multiplier = 0.0
	if s.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]: s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return s

static func paint(glass: bool) -> StandardMaterial3D:
	if not _paint.has(glass):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.9; m.metallic_specular = 0.2; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if glass: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.2
		m.vertex_color_is_srgb = false; _paint[glass] = even(m)
	return _paint[glass]

func _bag(part: String, glass: bool) -> Dictionary: return bags.get_or_add([part, glass], {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()})

func fan(points: Array, col: Color, part := "", glass := false, up := Vector3.ZERO) -> void:
	if points.size() < 3 or not on: return
	var b := _bag(part, glass); var n := Vector3.ZERO; for k in range(1, points.size() - 1): n += (points[k + 1] - points[0]).cross(points[k] - points[0])
	n = n.normalized(); var turned := up != Vector3.ZERO and n.dot(up) < 0.0; if turned: n = -n
	var from: int = b.v.size(); for p: Vector3 in points: b.v.append(p); b.n.append(n); b.c.append(col)
	for k in range(1, points.size() - 1): b.i.append_array([from, from + k + 1, from + k] if turned else [from, from + k, from + k + 1])      # which way round tells the engine which side is the front

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, part := "", glass := false) -> void: fan([a, b, c, d], col, part, glass)

## A box. `sides`: leave out what nobody sees: "t" its top, "b" its bottom.
func box(at: Transform3D, size: Vector3, col: Color, part := "", glass := false, without := "") -> void:
	var h := size * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK, ""], [Vector3.UP, Vector3.BACK, Vector3.RIGHT, "t"], [Vector3.BACK, Vector3.UP, Vector3.LEFT, ""]]:
		for s: float in [-1.0, 1.0]:
			if f[3] == "t" and ("t" if s > 0 else "b") in without: continue
			var n: Vector3 = f[0] * s; var u: Vector3 = f[1]; var v: Vector3 = f[2]; var c := n * h; var pu := u * h; var pv := v * h
			fan([at * (c - pu - pv), at * (c + pu - pv), at * (c + pu + pv), at * (c - pu + pv)], col, part, glass, at.basis * n)

func post(at: Vector3, r: float, high: float, col: Color, part := "", sides := 12) -> void:
	for k in sides:
		var a := TAU * k / sides; var b := TAU * (k + 1) / sides; var p := at + Vector3(cos(a), 0, sin(a)) * r; var q := at + Vector3(cos(b), 0, sin(b)) * r
		fan([p, q, q + Vector3.UP * high, p + Vector3.UP * high], col, part, false, Vector3(cos((a + b) * 0.5), 0, sin((a + b) * 0.5)))
	var ring: Array = []; for k in sides: ring.append(at + Vector3(cos(TAU * k / sides) * r, high, sin(TAU * k / sides) * r))
	fan(ring, col, part, false, Vector3.UP)

func mesh(glass: bool, part := "") -> ArrayMesh:
	var b: Dictionary = bags.get([part, glass], {}); if b.is_empty(): return null
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = b.v; a[Mesh.ARRAY_NORMAL] = b.n; a[Mesh.ARRAY_COLOR] = b.c; a[Mesh.ARRAY_INDEX] = b.i
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, paint(glass)); return m

func build(on: Node3D, far := 0.0) -> void:
	for k: Array in bags:
		var n := MeshInstance3D.new(); n.mesh = mesh(k[1], k[0]); n.name = ("Glass " if k[1] else "Solid ") + str(k[0]).validate_node_name(); n.visibility_range_end = far
		if k[1]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(n)

# ---------------------------------------------------------------- solid things

static func tri4(to: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void: to.append_array([a, b, c, a, c, d])
static func body(on: Node3D, tris: PackedVector3Array) -> StaticBody3D:
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(tris); c.shape = s; b.add_child(c); on.add_child(b); return b
