extends Node
## For tests/seen.mjs only: is anything hidden that should be seen? It finds every place where one can stand and looks all round from there.
## What sight.gd would hide is drawn all the same, in one glaring colour, and everything else it knows in black. Any glaring pixel is a fault.

const STEP := 0.75
const WIDE := Vector2i(160, 90)
const TURNS := 4
var host: Node3D
var m: Node3D
var view: SubViewport
var cam: Camera3D
var glare := StandardMaterial3D.new()
var black := StandardMaterial3D.new()
var things := {}                      # part -> its [geometry, ...]
var was := {}
var spots: Array[Vector3] = []
var came := {}                        # where each was reached from: to find a hole in a wall

func setup(h: Node3D) -> void:
	host = h; m = h.hall; for x: StandardMaterial3D in [glare, black]: x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; x.cull_mode = BaseMaterial3D.CULL_BACK; x.albedo_color = Color.BLACK
	view = SubViewport.new(); view.size = WIDE; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(view); cam = Camera3D.new(); view.add_child(cam); cam.near = 0.05; cam.far = 400.0; cam.fov = 75.0; cam.current = true
	m.sight.counted = true

## Every place one can stand: from these outwards, as far as one's body fits, no wall is in between and the floor goes on.
func find(from: Array) -> int:
	var space := host.get_world_3d().direct_space_state; var body := CapsuleShape3D.new(); body.radius = 0.28; body.height = 1.5; var q := PhysicsShapeQueryParameters3D.new(); q.shape = body; q.exclude = [host.walker.get_rid()]; var seen := {}; var todo: Array = []; spots.clear(); came.clear()
	for p: Array in from: todo.append(Vector3(p[0], p[1], p[2]))
	while not todo.is_empty():
		var p: Vector3 = todo.pop_back(); var key := Vector3i(roundi(p.x / STEP), roundi(p.y / 1.5), roundi(p.z / STEP)); if seen.has(key): continue
		seen[key] = true; var at := Vector3(key.x * STEP, p.y, key.z * STEP); var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at - Vector3(0, 0.6, 0), 0xFFFFFFFF, [host.walker.get_rid()])); if hit.is_empty() or hit.normal.y < 0.7: continue
		at.y = hit.position.y; q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.95, 0)); if not space.intersect_shape(q, 1).is_empty(): continue
		spots.append(at); for d: Vector3 in [Vector3(STEP, 0, 0), Vector3(-STEP, 0, 0), Vector3(0, 0, STEP), Vector3(0, 0, -STEP)]: if range(1, 4).all(func(k: int) -> bool: return space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, k * 0.45, 0), at + d + Vector3(0, k * 0.45, 0), 0xFFFFFFFF, q.exclude)).is_empty()): todo.append(at + d); if not came.has(at + d): came[at + d] = at
	return spots.size()

func _gather() -> void:
	for n: Variant in m.sight.parts.keys():
		if not is_instance_valid(n): m.sight.parts.erase(n); continue
		if things.has(n): continue
		var all: Array = n.find_children("*", "GeometryInstance3D", true, false); if n is GeometryInstance3D: all.append(n)
		things[n] = all.filter(func(g: GeometryInstance3D) -> bool: return not (g is Label3D) and not things.values().any(func(l: Array) -> bool: return g in l) and _solid(g))
		for g: GeometryInstance3D in all: if not g in things[n] and not (g is Label3D) and not _solid(g): _clear(g); if g.layers > 0 and not things.values().any(func(l: Array) -> bool: return g in l): things[n].append(g)
		was[n] = null

## Glass is left out here, but not the walls that are in one piece with it.
func _clear(g: GeometryInstance3D) -> void:
	var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
	if mesh == null or g.material_override: g.layers = 0; return
	if not made.has(mesh):
		var out := ArrayMesh.new()
		for i in mesh.get_surface_count(): var x := mesh.surface_get_material(i); if not (x is BaseMaterial3D and x.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or x is ShaderMaterial and x.shader and ("ALPHA" in x.shader.code)): out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		made[mesh] = out if out.get_surface_count() > 0 else null
	if made[mesh] == null: g.layers = 0
	elif g is MeshInstance3D: g.mesh = made[mesh]
	else: g.multimesh.mesh = made[mesh]
var made := {}

func _solid(g: GeometryInstance3D) -> bool:
	var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null; if mesh == null: return false
	for i in mesh.get_surface_count():
		var x: Material = g.material_override if g.material_override else (g as MeshInstance3D).get_active_material(i) if g is MeshInstance3D else mesh.surface_get_material(i)
		if x is BaseMaterial3D and x.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return false
		if x is ShaderMaterial and x.shader and ("ALPHA" in x.shader.code): return false
	return true

func _ask(feet: Vector3, eye: Vector3) -> void:
	host.walker.global_position = feet; host.walker.cam.global_position = eye; m.living.refresh(eye, true); m.rooms_look.refresh(eye, true)
	for z: Node3D in host.zones: if z != m and z.has_method("watch"): z.watch(z.to_local(feet), z.inside(z.to_local(feet)))

## Looks from the spots `from` to `to`; gives back [[x, y, z, which way, glaring pixels, holes, part], ...] of what is wrong.
func look(from: int, to: int) -> Array:
	var out := []; _gather()
	for i in range(from, mini(to, spots.size())):
		var eye := spots[i] + Vector3(0, 1.62, 0); _ask(spots[i], eye); _gather()
		for n: Variant in things.keys():
			if not is_instance_valid(n): things.erase(n); was.erase(n); continue
			n.visible = true; var on: bool = m.sight.parts[n]; if was[n] is bool and was[n] == on: continue
			was[n] = on; _paint(n, black if on else glare)
		RenderingServer.force_draw(false, 0.0)      # the first picture after a change still shows what was before
		for k in TURNS:
			cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, k * TAU / TURNS, 0)), eye); cam.force_update_transform(); var pics: Array[Image] = []      # without this it would only move with the next frame
			for c: Color in [Color(1, 0, 1), Color(0, 1, 0)]: glare.albedo_color = c; RenderingServer.force_draw(false, 0.0); pics.append(view.get_texture().get_image())
			var bad := _differ(pics[0], pics[1]); if bad > 2: out.append([snappedf(eye.x, 0.01), snappedf(spots[i].y, 0.01), snappedf(eye.z, 0.01), k, bad, m.sight.at(eye), _named(m.sight.at(eye))])
	return out

static func _differ(a: Image, b: Image) -> int:
	a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8); var x := a.get_data(); var y := b.get_data(); var n := 0
	if x == y: return 0
	for i in range(0, x.size(), 3): if x[i] - y[i] > 14 and y[i + 1] - x[i + 1] > 14: n += 1
	return n

func _paint(n: Variant, x: Material) -> void:
	for g: Variant in things[n]: if is_instance_valid(g): g.material_override = x

var told := {}
func _named(from: String) -> String: told[from] = told.get(from, 0) + 1; return _who() if told[from] <= 6 else "more"      # finding out takes a while

## Which part it is: the one without which the fewest glaring pixels are left.
func _who() -> String:
	var most := 1 << 30; var name_ := ""
	for n: Variant in things:
		if not is_instance_valid(n) or was[n] == true: continue
		_paint(n, black); RenderingServer.force_draw(false, 0.0); var pics: Array[Image] = []
		for c: Color in [Color(1, 0, 1), Color(0, 1, 0)]: glare.albedo_color = c; RenderingServer.force_draw(false, 0.0); pics.append(view.get_texture().get_image())
		_paint(n, glare); var left := _differ(pics[0], pics[1]); if left < most: most = left; name_ = str(n.get_path()).get_slice("Hall/", 1)
	RenderingServer.force_draw(false, 0.0); return name_

## For the test of the test: from now on this place is never to be seen from outside.
func blind(key: String) -> bool:
	var has: bool = m.sight.places.has(key); if has: m.sight.places[key].openings = []
	return has

## Can anybody in the hall look into the bathrooms? From every place to stand there, at the height of one's eyes, to the basins, the stalls and
## the middle of the rooms. Gives back [[from, to], ...] of every free line.
func private(rooms: Array) -> Array:
	var space := host.get_world_3d().direct_space_state; var out := []
	for f in range(1, m.N + 1):
		var fr: Transform3D = m.frame(m.C.two_tile_shops.bathrooms, f); var to: Array[Vector3] = []
		for r: Dictionary in rooms:
			for poly: Array in [r.sinks] + r.stalls:
				var c := Vector2.ZERO; for p: Array in poly: c += Vector2(p[0], p[1]) / poly.size()
				for y: float in [0.4, 1.0, 1.6]: to.append(fr * Vector3(c.x, y, c.y))
			for z: float in [-5.0, -9.0, -13.0]: for x: float in [1.5, 3.5, 6.0]: for y: float in [0.1, 1.6]: to.append(fr * Vector3(signf(r.sinks[0][0]) * x, y, z))
		for p: Vector3 in spots:
			var eye := p + Vector3(0, 1.62, 0); if absf(p.y - fr.origin.y) > 0.3 or m.sight.at(eye) != "hall": continue
			for t in to: if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, t)).is_empty(): out.append([[snappedf(eye.x, 0.1), snappedf(eye.z, 0.1)], [snappedf(t.x, 0.1), snappedf(t.y, 0.1), snappedf(t.z, 0.1)]]); break
	return out

## The steps from the nearest place to here back to where it began.
func way(x: float, y: float, z: float) -> Array:
	var p: Vector3 = spots[0]; for q in spots: if q.distance_to(Vector3(x, y, z)) < p.distance_to(Vector3(x, y, z)): p = q
	var out := []; var n := 0
	while n < 400:
		n += 1; out.append([snappedf(p.x, 0.01), snappedf(p.z, 0.01)]); var near: Variant = null
		for k: Vector3 in came: if Vector2(k.x - p.x, k.z - p.z).length() < 0.1 and absf(k.y - p.y) < 0.5: near = came[k]; break
		if near == null: break
		p = near
	return out
