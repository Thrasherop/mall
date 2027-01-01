extends RefCounted
## Block by Block (parts/blocks): one room behind both its fronts. Its frame is the corner where they meet, +z to the hall.

const Batch := preload("res://shops/batch.gd")
const DIR := "res://parts/blocks/"
var paints := {}

func paint(key: String, where := "") -> Material:
	var id := key + (where if key == "field" else ""); if paints.has(id): return paints[id]
	var pic := Batch.tex(DIR + "materials/", key); var out: Material
	if key == "field":
		var s := ShaderMaterial.new(); s.shader = load(DIR + "field.gdshader"); s.set_shader_parameter("atlas", pic); s.set_shader_parameter("shop", where == "shop"); out = s
		if where == "shop": s.set_shader_parameter("shop_light", Batch.tex(DIR + "materials/", "shop_light"))
	else: var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_texture = pic; s.texture_repeat = false; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; out = s
	paints[id] = out; return out

## Its one sign, over the corner.
func sign(on: Node3D) -> void: var b := Batch.new(); b.put(DIR + "sign.glb", Transform3D.IDENTITY, paint); b.finish(on)

func build(m: Node3D, shop: Node3D) -> void:
	var b := Batch.new(); b.put(DIR + "shop.glb", Transform3D.IDENTITY, paint.bind("shop")); b.finish(shop)
	for q: Array in Batch.read(DIR + "shop.json"): m.stop(shop.global_transform * Transform3D(Basis.IDENTITY, Vector3(q[0][0], q[0][1], q[0][2])), Vector3(q[1][0], q[1][1], q[1][2]))
