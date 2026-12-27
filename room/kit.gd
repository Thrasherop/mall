class_name Kit
## Loads the models and gives them their materials. Every piece uses the same few material names, so colours live here.

const COLORS := {"cream": "f6ead7", "white": "fffaf1", "teal": "0f7f86", "coral": "e2608f", "brass": "d9a441", "plum": "2d2438", "walnut": "5a3320",
	"leaf": "3f8f5b", "terracotta": "c96b45", "metal": "9aa0ab", "dark": "17131f", "glow_a": "ffd9a0", "glow_b": "9fe8ff",
	"book_1": "9c3d38", "book_2": "3d6b4a", "book_3": "34507e", "book_4": "c08a35", "book_5": "e6d6b4"}
const GLOW := {"neon": ["ff4fd8", "36e2ec"], "space": ["ffd27a", "7fb6ff"], "books": ["ffd9a0", "ffd9a0"]}
static var cache := {}

static func mat(n: String, shop: Dictionary) -> Material:
	n = n.get_slice(".", 0)
	var hex: String = COLORS.get(n, "cccccc")
	if n == "main" or n == "accent":
		hex = shop.colors[0 if n == "main" else 1] if shop.has("colors") else COLORS["teal" if n == "main" else "coral"]
	if n.begins_with("glow") and GLOW.has(shop.get("look", "")): hex = GLOW[shop.look][0 if n == "glow_a" else 1]
	var key := n + hex
	if cache.has(key): return cache[key]
	var m: Material
	if n == "water":
		var w := ShaderMaterial.new(); w.shader = preload("res://shaders/water.gdshader"); m = w
	else:
		var s := StandardMaterial3D.new(); var c := Color.html(hex); s.albedo_color = c; s.roughness = 0.7; m = s
		s.cull_mode = BaseMaterial3D.CULL_DISABLED      # some flat details face away; drawing both sides costs little here
		if n.begins_with("glow"): s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = c * 1.08
		elif n == "glass":
			s.albedo_color = Color(0.86, 0.95, 1.0, 0.13); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.05; s.metallic_specular = 0.9
		elif n == "brass": s.metallic = 0.75; s.roughness = 0.32
		elif n == "metal": s.metallic = 0.5; s.roughness = 0.4
		elif n == "leaf": s.roughness = 0.6
	cache[key] = m
	return m

## Returns the piece, or a plain box of the given size while its model doesn't exist yet.
static func piece(n: String, shop := {}, stand_in := Vector3.ONE) -> Node3D:
	var path := "res://models/%s.glb" % n
	if not ResourceLoader.exists(path):
		var h := Node3D.new(); h.add_child(box(Vector3(0, stand_in.y * 0.5, 0), stand_in, "cream")); return h
	var root: Node3D = (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			m.set_surface_override_material(i, mat(src.resource_name if src else "cream", shop))
	return root

static func label(t: String, f: Font, max_w: float, max_h: float, c: Color, glow := 1.0) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font = f; l.font_size = 96; l.outline_size = 0; l.double_sided = false
	l.modulate = Color(c.r * glow, c.g * glow, c.b * glow, 1.0)
	var s := f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 96)
	l.pixel_size = minf(max_w / maxf(s.x, 1.0), max_h / maxf(s.y, 1.0)); return l

static func box(p: Vector3, s: Vector3, n: String, shop := {}) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; m.mesh = b; m.position = p; m.material_override = mat(n, shop); return m
