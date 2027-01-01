extends RefCounted
## The gallery's rooms (parts/gallery) and the Stables' building: both from one maker, with the same finishes. Without pictures and horses.

const Batch := preload("res://shops/batch.gd")
const Build := preload("res://kit/build.gd")
const DIR := "res://parts/gallery/"
const OLD := ["boards", "wood", "stone", "glass", "plaster", "dark_metal", "hide", "straw", "linen", "typeface", "leaf", "guide"]
var finishes: RefCounted
var frames: Node3D                    # the exhibit's empty frames: they go when it is closed

func _finishes(at: Transform3D) -> void:
	finishes = load(DIR + "finishes.gd").new(); finishes.tile = at
	for k: String in OLD: if k in ["wood", "stone", "glass", "plaster", "dark_metal"] or ResourceLoader.exists(DIR + "materials/%s.png" % k): finishes.textures[k] = Batch.tex(DIR + "materials/", k)

func gallery_sign(on: Node3D) -> void: _finishes(on.global_transform); var b := Batch.new(); b.put(DIR + "gallery_title.glb", Transform3D.IDENTITY, Callable(finishes, "get_finish")); b.finish(on)
func stables_signs(on: Node3D) -> void:
	_finishes(on.global_transform); var b := Batch.new(); for q: Array in Batch.read(DIR + "bays.json"): b.put(DIR + "stable_title.glb", Batch.at(q[0], q[1], q[2], q[3]), Callable(finishes, "get_finish"))
	b.finish(on)

func gallery(m: Node3D, front: Node3D, back: Node3D) -> void:
	_finishes(front.global_transform); var b := Batch.new(); var fr := front.global_transform; var paint := Callable(finishes, "get_finish")
	for k: String in ["gallery", "frames_01", "passage"]: b.put(DIR + k + ".glb", Transform3D.IDENTITY, paint)
	b.finish(front)
	for i in range(2, 6): b.put(DIR + "room_%02d.glb" % i, Transform3D.IDENTITY, paint); if i < 5: b.put(DIR + "frames_%02d.glb" % i, Transform3D.IDENTITY, paint)
	b.finish(back); frames = Node3D.new(); frames.name = "Exhibit frames"; back.add_child(frames); b.put(DIR + "frames_05.glb", Transform3D.IDENTITY, paint); b.finish(frames)
	for o: Dictionary in Batch.read(DIR + "gallery_furniture.json"):
		var c := Vector3(o.center[0], o.center[1], o.center[2])
		if o.has("radius"): Build.post(m.solid, fr * Vector3(c.x, 0, c.z), o.radius, 1.0)
		else: m.stop(fr * Transform3D(Basis(Vector3.UP, o.yaw), c), Vector3(o.box[0], o.box[1], o.box[2]))

## The Stables. `inner` stands in the frame of both tiles together; the old room's own begins 2 m further in. It opens right behind the glass:
## its side walls go on to both ends of the front, which has a corner in the middle.
func stables(m: Node3D, inner: Node3D) -> void:
	var fr := inner.global_transform; _finishes(fr); finishes.stable = true; finishes.old_room = fr * Batch.at(0, 0, -2); var b := Batch.new(); var paint := Callable(finishes, "get_finish"); var old := Batch.at(0, 0, -2); var plan: Dictionary = Batch.read(DIR + "stable_placements.json")
	for k: String in plan: for p: Array in plan[k]: b.put(DIR + k + ".glb", old * Batch.at(p[0], p[1], p[2]), paint)
	# the walls and trusses are the ones the live Stables have
	var g: Callable = finishes.grain
	for x: float in [-1.0, 1.0]:
		_panels(b, old, x * (7.4 if x > 0 else 7.88), -0.15 if x > 0 else 2.66, x * (7.88 if x > 0 else 7.4), 2.66 if x > 0 else -0.15, 2)
		var over := old * Transform3D(Basis(Vector3.UP, -x * 0.101), Vector3(x * 3.98, 0, 1.75 + 3.98 * 0.1014)); b.slab(over * Batch.at(0, 3.36, 0), Vector3(8.1, 1.1, 0.06), g.call(0)); b.slab(over * Batch.at(0, 2.84, -0.03), Vector3(8.1, 0.14, 0.12), g.call(2)); b.slab(over * Batch.at(0, 3.83, -0.03), Vector3(8.1, 0.14, 0.12), g.call(2))
		for q: Array in [[-0.15, -10.05, 5], [-10.35, -34.41, 12]]: _panels(b, old, x * 7.4, q[1] if x > 0 else q[0], x * 7.4, q[0] if x > 0 else q[1], q[2])
		_panels(b, old, minf(x * 5.3, x * 7.4), -10.0, maxf(x * 5.3, x * 7.4), -10.0, 1); _panels(b, old, maxf(x * 5.3, x * 7.4), -10.4, minf(x * 5.3, x * 7.4), -10.4, 1); b.slab(old * Batch.at(x * 6.35, 1.95, -10.2), Vector3(2.1, 3.9, 0.36), g.call(0))
	for y: float in [0.004, 3.9]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var up := y < 1.0; st.set_normal(Vector3.UP if up else Vector3.DOWN)
		for t: Array in [[Vector2(-7.4, 0), Vector2(-7.98, 2.81), Vector2(0, 2)], [Vector2(-7.4, 0), Vector2(0, 2), Vector2(7.4, 0)], [Vector2(7.4, 0), Vector2(0, 2), Vector2(7.98, 2.81)]]:
			for k: int in ([0, 1, 2] if ((t[1] - t[0]).cross(t[2] - t[0]) > 0.0) == up else [0, 2, 1]): st.set_normal(Vector3.UP if up else Vector3.DOWN); st.set_uv(t[k] / 1.6); st.add_vertex(Vector3(t[k].x, y, t[k].y))
		st.index(); b.add(st.commit(), 0, old, g.call(3) if up else finishes.get_finish("ceiling"))
	_panels(b, old, -7.4, -34.4, 7.4, -34.4, 7, 2.2)
	for z: float in [-0.05, -4.12, -8.04, -14.4, -18.4, -22.4, -26.4, -30.4]: _coated(b, "truss", old * Batch.at(0, 3.9, z), true)
	for q: Array in [[0.0, -10.2], [-10.2, -34.4]]: var p := PlaneMesh.new(); p.size = Vector2(14.8, q[0] - q[1]); b.add(p, 0, old * Batch.at(0, 0.004, (q[0] + q[1]) * 0.5), g.call(3))
	b.slab(old * Batch.at(0, 3.95, -17.2), Vector3(14.8, 0.1, 34.4), finishes.get_finish("ceiling")); b.finish(inner)

func _panels(b: Batch, old: Transform3D, x: float, z: float, x2: float, z2: float, count: int, thick := 1.0) -> void:
	var step := Vector3(x2 - x, 0, z2 - z) / count; var turn := Basis(Vector3.UP, atan2(-step.z, step.x)) * Basis.from_scale(Vector3(step.length() * 0.5, 3.92 / 3.9, thick))
	for i in count: _coated(b, "wall_stable", old * Transform3D(turn, Vector3(x, -0.01, z) + step * (i + 0.5)), false)

func _coated(b: Batch, model: String, at: Transform3D, beam: bool) -> void:
	for p: Array in Batch.pieces(DIR + model + ".glb"):
		for i in (p[1] as Mesh).get_surface_count():
			var n: String = (p[1] as Mesh).surface_get_material(i).resource_name; b.add(p[1], i, at * (p[2] as Transform3D), finishes.grain({"main": 0, "walnut": 2 if beam else 1, "dark": 4, "metal": 4, "brass": 5}.get(n, 1)))
