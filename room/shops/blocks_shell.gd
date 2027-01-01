extends RefCounted
## Block by Block (parts/blocks): the shop, the way through and the landscape.

const Batch := preload("res://shops/batch.gd")
const DIR := "res://parts/blocks/"
var paints := {}

func paint(key: String, where := "") -> Material:
	var id := key + (where if key == "field" else ""); if paints.has(id): return paints[id]
	var pic := Batch.tex(DIR + "materials/", key); var out: Material
	if key == "field":
		var s := ShaderMaterial.new(); s.shader = load(DIR + "field.gdshader"); s.set_shader_parameter("atlas", pic); s.set_shader_parameter("landscape", where == "valley"); s.set_shader_parameter("shop", where == "shop"); out = s
		if where == "shop": s.set_shader_parameter("shop_light", Batch.tex(DIR + "materials/", "shop_light"))
	else: var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_texture = pic; s.texture_repeat = false; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; out = s
	paints[id] = out; return out

func signs(on: Array) -> void: for k in 2: var b := Batch.new(); b.put(DIR + "band_%d.glb" % (17 + k), Transform3D.IDENTITY, paint); b.finish(on[k])

func build(m: Node3D, shop: Node3D, field: Node3D) -> void:
	var b := Batch.new()
	for q: Array in [["shop", shop], ["passage", shop], ["valley", field]]:
		b.put(DIR + q[0] + ".glb", Transform3D.IDENTITY, paint.bind(q[0])); _solid(m, q[0], (q[1] as Node3D).global_transform)
		b.finish(q[1])      # the landscape's shader looks at where each corner is in its own piece, so none are put together across pieces

func _solid(m: Node3D, key: String, at: Transform3D) -> void:
	var body := StaticBody3D.new(); body.name = "Blocks " + key; body.transform = at; var sizes := {}
	for q: Array in Batch.read(DIR + key + ".json"):
		var s := Vector3(q[1][0], q[1][1], q[1][2])
		if not sizes.has(s): var x := BoxShape3D.new(); x.size = s; sizes[s] = x
		var o := body.create_shape_owner(body); body.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, Vector3(q[0][0], q[0][1], q[0][2]))); body.shape_owner_add_shape(o, sizes[s])
	m.solid.add_child(body)
