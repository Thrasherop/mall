extends Node3D
## The mall's hall, on two floors. Shops come from shops.json, so adding one never means editing this.
## Models by GPT-6.3 Astra are only looked at; what you stand on and bump into is built here beside them.

const Build := preload("res://kit/build.gd")
const Front := preload("res://mall/front.gd")
const Lift := preload("res://mall/lift.gd")
const Ride := preload("res://kit/ride.gd")
const M := "res://mall/models/"
const HALF := 7.0                    # half the hall's width
const BAY := 8.0                     # one shop unit
const UP := 4.6                      # the upper floor
const EDGE := 3.8                    # where the upper walkways end
const FAR := 16.0                    # the court at the far end, with escalators and lift
const LAND := 5.0                    # depth of the upper landing
const LIP := 0.008                   # tiles, and the plates of lift and escalators, lie this much above the slab they rest on
const UNDER := -0.008                # and a shadow under one of those must lie lower than Build.shade() puts it

var host: Node3D
var data := {}
var fronts := {}                     # by shop id: its first front
var others := {}                     # and the rest of them, for a shop that takes several units
var z_near := 6.0
var z_far := -40.0
var rows := 3
var above := 0.0                     # 0 on the ground floor, 1 upstairs
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func inside(p: Vector3) -> bool: return absf(p.x) < HALF + 3.0
## Upstairs is closer to the glass roof, but its cream walls would wash out in the same light.
func mood() -> Dictionary: return {"sky": Color.html("9db8cf"), "ambient": Color.html("ffe0c4"), "energy": lerpf(0.66, 0.5, above), "sun": lerpf(0.75, 0.52, above), "fill": lerpf(0.25, 0.16, above)}
func watch(p: Vector3, _here: bool) -> void: above = clampf(p.y / UP, 0.0, 1.0)

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Hall"
	var low: Array = []; var high: Array = []
	for pinned in [true, false]:         # shops with a unit of their own first; the others fill the gaps in order
		for s: Dictionary in d.get("shops", []):
			var at := int(s.get("unit", 0)) - 1
			if (at >= 0) != pinned: continue
			for level: float in s.get("floors", [1.0]):
				var list: Array = high if int(level) == 2 else low
				if at < 0: at = list.find({}); at = list.size() if at < 0 else at
				for w in int(s.get("wide", 1)):         # side by side means every second number: 1 and 3 are neighbours on the left
					while list.size() <= at + w * 2: list.append({})
					list[at + w * 2] = s
	for i in int(d.get("empty", 0)): low.append({})
	while low.size() % 2: low.append({})
	while high.size() < 2 or high.size() % 2: high.append({})
	rows = maxi(2, maxi(low.size(), high.size()) / 2); z_far = -2.0 - BAY * rows - FAR
	for list: Array in [low, high]:
		for i in rows * 2:
			var up := list == high
			if up and i >= list.size(): _upper_wall(-1.0 if i % 2 == 0 else 1.0, _row_z(i)); continue
			var f := Front.new(); add_child(f); f.position = Vector3(-HALF if i % 2 == 0 else HALF, UP if up else 0.0, _row_z(i)); f.rotation.y = PI / 2 if i % 2 == 0 else -PI / 2
			var shop: Dictionary = list[i] if i < list.size() else {}; f.setup(host, shop, up, fronts.has(str(shop.get("id", ""))))
			if shop.is_empty(): continue
			if fronts.has(str(shop.id)): others.get_or_add(str(shop.id), []).append(f)
			else: fronts[str(shop.id)] = f
	for id: String in others:       # one room behind all of a shop's fronts: it begins in the middle of those on its lowest floor
		var f: Node3D = fronts[id]; var sum := f.position; var n := 1
		for o: Node3D in others[id]: if o.upper == f.upper: sum += o.position; n += 1
		f.room = Transform3D(f.basis, sum / n) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -f.deep))
	_sky(); _shell(); _floor(); _far_end(); _furniture()

func _row_z(i: int) -> float: return -6.0 - floorf(i / 2.0) * BAY
func _put(n: String, p: Vector3, turn := 0.0, tint := {}) -> Node3D: var m := Build.piece(M + n + ".glb", tint, Vector3(0.5, 0.5, 0.5)); m.position = p; m.rotation.y = turn; add_child(m); return m

func _upper_wall(s: float, z: float) -> void: _put("upper_wall", Vector3(0, 0, z), 0.0 if s < 0 else PI); Build.solid(self, Vector3(s * (HALF + 0.05), UP + 1.5, z), Vector3(0.5, 3.0, BAY))

func _sky() -> void:
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 78; s.height = 156; s.radial_segments = 24; s.rings = 12; m.mesh = s; m.position = Vector3(0, 0, (z_near + z_far) * 0.5); var mat := ShaderMaterial.new(); mat.shader = preload("res://mall/shaders/sky.gdshader"); m.material_override = mat; add_child(m)

func _shell() -> void:
	var bays := int((z_near - z_far) / BAY)
	for b in bays:
		var z := z_near - BAY * (b + 0.5); _put("roof_bay", Vector3(0, 0, z)); var plain_bay := b == 0 or b > rows
		for s: float in [-1.0, 1.0]:
			var t := 0.0 if s < 0 else PI; var g := _put("gallery_bay", Vector3(0, 0, z), t)
			if b == bays - 1: g.scale.z = (BAY - LAND) / BAY; g.position.z = z_far + LAND + (BAY - LAND) * 0.5       # the landing takes over from here
			if plain_bay: _put("wall_bay", Vector3(0, 0, z), t); Build.solid(self, Vector3(s * (HALF + 0.05), 2.1, z), Vector3(0.5, 4.3, BAY)); _upper_wall(s, z)
	for r in rows + 1:
		for s: float in [-1.0, 1.0]: var z := -2.0 - BAY * r; _put("pillar", Vector3(s * (HALF - 0.1), 0, z), -s * PI / 2); Build.solid(self, Vector3(s * (HALF - 0.1), 2.1, z), Vector3(0.32, 4.24, 0.62)); add_child(Build.box(Vector3(s * (HALF - 0.05), UP + 1.38, z), Vector3(0.3, 2.76, 0.62), "cream")); add_child(Build.box(Vector3(s * (HALF - 0.07), UP + 2.6, z), Vector3(0.36, 0.1, 0.68), "brass"))
	var long := z_near - z_far; var mid := (z_near + z_far) * 0.5; var walk := z_near - z_far - LAND; var walk_z := (z_near + z_far + LAND) * 0.5
	for s: float in [-1.0, 1.0]:
		Build.solid(self, Vector3(s * (HALF + EDGE) * 0.5, UP - 0.175, walk_z), Vector3(HALF - EDGE, 0.35, walk)); Build.solid(self, Vector3(s * (EDGE + 0.07), UP + 0.53, walk_z), Vector3(0.12, 1.06, walk))
		Build.solid(self, Vector3(s * (HALF + 0.25), 8.6, mid), Vector3(0.5, 2.6, long))
	for e: Array in [[z_near, PI, 0.2], [z_far, 0.0, -0.2]]:
		var w := _put("end_wall", Vector3(0, 0, e[0]), e[1]); var at := w.find_child("sign", true, false) as Node3D; var l := Build.label(str(data.get("title", "The Mall")).to_upper(), plain, 5.4, 0.6, Color.html("ffd98a"), 1.1); l.position = (at.position if at else Vector3(0, 3.7, 0.12)) + Vector3(0, 0, 0.03); w.add_child(l)
		Build.solid(self, Vector3(0, 5, e[0] + e[2] * 0.65), Vector3(HALF * 2 + 1, 10, 0.5)); Build.solid(self, Vector3(0, 6.6, e[0] - e[2]), Vector3(1.9, 1.9, 0.5))      # the wall and its clock
	Build.solid(self, Vector3(0, 10.4, mid), Vector3(HALF * 2 + 1, 0.5, long))
	for s: float in [-1.0, 1.0]: add_child(Build.box(Vector3(s * (HALF + 0.125), 4.3775, mid), Vector3(0.23, 0.365, long), "cream"))      # between the shopfronts and the floor above them

func _floor() -> void:
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(HALF * 2, z_near - z_far); m.mesh = pm; m.position = Vector3(0, 0, (z_near + z_far) * 0.5); var mat := ShaderMaterial.new(); mat.shader = preload("res://mall/shaders/floor.gdshader"); var at := PackedVector4Array(); var col := PackedColorArray()
	var all := fronts.values(); for list: Array in others.values(): all.append_array(list)
	for f: Node3D in all:
		if f.upper or at.size() >= 16: continue
		at.append(Vector4(f.position.x * 0.86, f.position.z, 0.35 if f.kind == "soon" else 0.75, 0)); col.append(Color.html(f.shop.colors[1]))
	mat.set_shader_parameter("shops", at.size()); at.resize(16); col.resize(16); mat.set_shader_parameter("shop_at", at); mat.set_shader_parameter("shop_col", col); m.material_override = mat; add_child(m)
	Build.solid(self, Vector3(0, -0.25, (z_near + z_far) * 0.5), Vector3(HALF * 2 + 1, 0.5, z_near - z_far + 1))

	# upstairs: tiles too, or the bright cream floor runs into the walls
	var tiles := ShaderMaterial.new(); tiles.shader = preload("res://mall/shaders/upper_floor.gdshader"); var front := z_far + LAND
	for q: Array in [[-HALF, -EDGE - 0.12, z_near, front], [EDGE + 0.12, HALF, z_near, front], [-HALF, HALF, front - 0.1, z_far]]:
		var u := MeshInstance3D.new(); var up := PlaneMesh.new(); up.size = Vector2(q[1] - q[0], q[2] - q[3]); u.mesh = up; u.position = Vector3((q[0] + q[1]) * 0.5, UP + LIP, (q[2] + q[3]) * 0.5); u.material_override = tiles; add_child(u)

# ---------------------------------------------------------------- the far end: escalators, lift, landing

func _far_end() -> void:
	var front := z_far + LAND; _put("landing", Vector3(0, 0, front))
	Build.solid(self, Vector3(0, UP - 0.175, front - LAND * 0.5), Vector3(HALF * 2, 0.35, LAND)); Build.solid(self, Vector3(-2.76, UP + 0.53, front - 0.05), Vector3(2.1, 1.06, 0.12))
	for x: float in [-1.67, 1.75]: Build.solid(self, Vector3(x, UP + 0.53, front - 0.05), Vector3(0.12, 1.06, 0.12))
	for s: float in [-1.0, 1.0]: Build.post(self, Vector3(s * 5.4, 0, front - 0.5), 0.32, 4.3)
	var ride := Ride.new(); add_child(ride); ride.position = Vector3(0, 0, front + Ride.LONG); ride.setup(host)
	var lift := Lift.new(); lift.position = Vector3(2.8, 0, front + 0.98); add_child(lift); lift.setup(host); Build.shade(self, Vector3(2.8, UNDER, front + 0.98), Vector2(2.1, 2.1), 0.35)

# ---------------------------------------------------------------- furniture

func _furniture() -> void:
	var fz := -6.0 - BAY * minf(1, rows - 1)
	_put("fountain", Vector3(0, 0, fz)); Build.shade(self, Vector3(0, 0, fz), Vector2(5.4, 5.4)); Build.post(self, Vector3(0, 0, fz), 2.5, 0.52); Build.post(self, Vector3(0, 0, fz), 0.45, 3.2)
	for m: MeshInstance3D in find_children("water*", "MeshInstance3D", true, false):
		var w := ShaderMaterial.new(); w.shader = preload("res://mall/shaders/water.gdshader"); m.material_override = w
	for s: float in [-1.0, 1.0]:
		for at: Vector2 in [Vector2(5.4, 4.4), Vector2(4.9, z_far + 12.0)]: _put("planter_palm", Vector3(s * at.x, 0, at.y), s * 0.7 + at.y); Build.post(self, Vector3(s * at.x, 0, at.y), 0.74, 0.62); Build.post(self, Vector3(s * at.x, 0, at.y), 0.18, 3.0); Build.shade(self, Vector3(s * at.x, 0, at.y), Vector2(1.7, 1.7))
		_bench(Vector3(s * 2.6, 0, fz + 5.0), -s * PI / 2); _bench(Vector3(s * 6.3, UP, fz - 1.0 - BAY * 1.5), -s * PI / 2)
		for dz: float in [3.3, -3.6]: _put("lamp", Vector3(s * 3.4, 0, fz + dz)); Build.post(self, Vector3(s * 3.4, 0, fz + dz), 0.2, 3.0); Build.shade(self, Vector3(s * 3.4, 0, fz + dz), Vector2(0.6, 0.6))
		_low(Vector3(s * 6.2, 0, 1.6), PI / 2); _low(Vector3(s * 5.9, UP, 2.0), 0.0); _put("bin", Vector3(s * 6.3, 0, -0.6)); Build.post(self, Vector3(s * 6.3, 0, -0.6), 0.3, 0.9)
	_put("cart", Vector3(-4.6, 0, fz - 4.4), 0.9); Build.solid(self, Vector3(-4.6, 0.7, fz - 4.4), Vector3(1.8, 1.4, 1.0), Vector3(0, 0.9, 0)); Build.shade(self, Vector3(-4.6, 0, fz - 4.4), Vector2(2.1, 1.6))
	var colors := [{"main": "0f7f86", "accent": "f2b84b"}, {"main": "e2608f", "accent": "fffaf1"}, {"main": "2d2438", "accent": "d9a441"}]
	for i in rows: _put("banner", Vector3(0, 8.9, -2.0 - BAY * i), 0.0, colors[i % 3])
	_directory(Vector3(4.5, 0, -0.5))

func _bench(p: Vector3, turn: float) -> void: _put("bench", p, turn); Build.solid(self, p + Vector3(0, 0.23, 0), Vector3(1.9, 0.46, 0.6), Vector3(0, turn, 0)); Build.shade(self, p, Vector2(0.9, 2.1))
func _low(p: Vector3, turn: float) -> void: _put("planter_low", p, turn); Build.solid(self, p + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 0.8), Vector3(0, turn, 0)); Build.shade(self, p, Vector2(1.0, 2.6) if turn != 0.0 else Vector2(2.6, 1.0))

func _directory(p: Vector3) -> void:
	var d := _put("directory", p, -0.8); Build.solid(self, p + Vector3(0, 1.1, 0), Vector3(1.3, 2.2, 0.5), Vector3(0, -0.8, 0)); Build.shade(self, p, Vector2(1.4, 0.9))
	var at := d.find_child("face", true, false) as Node3D; var board := Node3D.new(); d.add_child(board); board.position = at.position if at else Vector3(0, 1.3, 0.12); board.rotation.x = -0.14
	var y := 0.6
	for f in [2, 1]:
		var head := Build.label("UPSTAIRS" if f == 2 else "GROUND FLOOR", plain, 0.8, 0.075, Color.html("f2b84b")); head.position = Vector3(0, y, 0.02); board.add_child(head); y -= 0.13
		for s: Dictionary in data.get("shops", []):
			if not float(f) in s.get("floors", [1.0]) or y < -0.66: continue
			var n := Build.label(s.name + (" (soon)" if s.soon else ""), plain, 0.92, 0.09, Color.html("fffaf1")); n.position = Vector3(0, y, 0.02); board.add_child(n); y -= 0.15
		y -= 0.07
