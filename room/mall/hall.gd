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
const NOSE := 0.135                  # its edge is rounded that far in: the walkways run on up to where it is flat, or one looks into them from below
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
var sun := 35.0                      # how high the sun stands over Utah, in degrees, and where (180 is south)
var sun_at := 200.0
var hands: Array = []                # of every clock: [hour, minute, second]
var sky: ShaderMaterial
var _asked := -INF
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func inside(p: Vector3) -> bool: return absf(p.x) < HALF + 3.0
## Upstairs is closer to the glass roof, but its cream walls would wash out in the same light.
## By day the light comes through the glass, at night from the mall's own warm lamps, with a little moon.
func mood() -> Dictionary:
	var day := smoothstep(-7.0, 9.0, sun); var low := smoothstep(-6.0, 1.0, sun) * (1.0 - smoothstep(6.0, 22.0, sun))      # low: the red sun near the horizon
	return {"sky": Color.html("0b1230").lerp(Color.html("9db8cf"), day).lerp(Color.html("d98a63"), low * 0.5), "ambient": Color.html("ffc48c").lerp(Color.html("ffe0c4"), day).lerp(Color.html("ffc9a0"), low * 0.5), "energy": lerpf(0.66, 0.5, above) * lerpf(0.72, 1.0, day),
		"sun": lerpf(0.75, 0.52, above) * lerpf(0.16, 1.0, day), "fill": lerpf(0.25, 0.16, above) * lerpf(0.5, 1.0, day), "sun_color": Color.html("8fa6ff").lerp(Color.html("ffd9a8"), day).lerp(Color.html("ff9a5c"), low * 0.7), "fill_color": Color.html("7f8fe0").lerp(Color.html("a8c4ff"), day)}
func watch(p: Vector3, _here: bool) -> void:
	above = clampf(p.y / UP, 0.0, 1.0); var now := Time.get_ticks_msec() / 1000.0
	if now - _asked > 0.5: _asked = now; _utah()

## Every clock shows the time in Utah, and the sky above the glass is the one over Salt Lake City (the page works it out).
func _utah() -> void:
	var t: PackedStringArray = str(host.js.utah()).split(",") if host.js and host.js.utah != null else PackedStringArray(["10", "10", "0", "35", "200"]); if t.size() < 5: return
	var s := float(t[2]); var m := float(t[1]) + s / 60.0; var h := fmod(float(t[0]), 12.0) + m / 60.0; sun = float(t[3]); sun_at = float(t[4])
	for c: Array in hands: c[0].rotation.z = -TAU * h / 12.0; c[1].rotation.z = -TAU * m / 60.0; c[2].rotation.z = -TAU * s / 60.0
	if sky: var a := deg_to_rad(sun); var b := deg_to_rad(sun_at - 180.0); sky.set_shader_parameter("sun", Vector3(sin(b) * cos(a), sin(a), cos(b) * cos(a)))      # the entrance looks south

## The hands of a clock whose middle is here, on its face (+Z).
func _clock(on: Node3D, at: Vector3) -> void:
	var c := Node3D.new(); Build.moves(c); c.position = at; on.add_child(c); var all: Array = []
	for q: Array in [[0.60, 0.085, 0.030, "brass"], [0.80, 0.060, 0.058, "brass"], [0.84, 0.018, 0.080, "coral"]]: var n := Node3D.new(); c.add_child(n); n.add_child(Build.box(Vector3(0, q[0] * 0.5 - 0.07, q[2]), Vector3(q[1], q[0] + 0.14, 0.018), q[3])); all.append(n)
	var hub := MeshInstance3D.new(); var k := CylinderMesh.new(); k.top_radius = 0.075; k.bottom_radius = 0.085; k.height = 0.05; k.radial_segments = 20; k.rings = 1; hub.mesh = k; hub.material_override = Build.mat("brass"); hub.rotation.x = PI / 2; hub.position.z = 0.112; c.add_child(hub); hands.append(all)

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Hall"; set_meta("joins", Vector3(40, 40, 18))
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
	_sky(); _shell(); _floor(); _far_end(); _furniture(); _utah()

func _row_z(i: int) -> float: return -6.0 - floorf(i / 2.0) * BAY
func _put(n: String, p: Vector3, turn := 0.0, tint := {}) -> Node3D: var m := Build.piece(M + n + ".glb", tint, Vector3(0.5, 0.5, 0.5)); m.position = p; m.rotation.y = turn; add_child(m); return m

func _upper_wall(s: float, z: float) -> void: _put("upper_wall", Vector3(0, 0, z), 0.0 if s < 0 else PI); Build.solid(self, Vector3(s * (HALF + 0.05), UP + 1.5, z), Vector3(0.5, 3.0, BAY))

func _sky() -> void:
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 78; s.height = 156; s.radial_segments = 24; s.rings = 12; m.mesh = s; m.position = Vector3(0, 0, (z_near + z_far) * 0.5); sky = ShaderMaterial.new(); sky.shader = preload("res://mall/shaders/sky.gdshader"); m.material_override = sky; add_child(m)

func _shell() -> void:
	var bays := int((z_near - z_far) / BAY)
	for b in bays:
		var z := z_near - BAY * (b + 0.5); _put("roof_bay", Vector3(0, 0, z)); var plain_bay := b == 0 or b > rows
		for s: float in [-1.0, 1.0]:
			var t := 0.0 if s < 0 else PI; var g := _put("gallery_bay", Vector3(0, 0, z), t)
			if b == bays - 1: var long_ := BAY - LAND + NOSE; g.scale.z = long_ / BAY; g.position.z = z_far + LAND - NOSE + long_ * 0.5       # the landing takes over from here
			if plain_bay: _put("wall_bay", Vector3(0, 0, z), t); Build.solid(self, Vector3(s * (HALF + 0.05), 2.1, z), Vector3(0.5, 4.3, BAY)); _upper_wall(s, z)
	for r in rows + 1:
		for s: float in [-1.0, 1.0]: var z := -2.0 - BAY * r; _put("pillar", Vector3(s * (HALF - 0.1), 0, z), -s * PI / 2); Build.solid(self, Vector3(s * (HALF - 0.1), 2.1, z), Vector3(0.32, 4.24, 0.62)); add_child(Build.box(Vector3(s * (HALF - 0.05), UP + 1.38, z), Vector3(0.3, 2.76, 0.62), "cream")); Build.solid(self, Vector3(s * (HALF - 0.05), UP + 1.38, z), Vector3(0.3, 2.76, 0.62)); add_child(Build.box(Vector3(s * (HALF - 0.07), UP + 2.6, z), Vector3(0.36, 0.1, 0.68), "brass"))
	var long := z_near - z_far; var mid := (z_near + z_far) * 0.5; var walk := z_near - z_far - LAND; var walk_z := (z_near + z_far + LAND) * 0.5
	for s: float in [-1.0, 1.0]:
		Build.solid(self, Vector3(s * (HALF + EDGE) * 0.5, UP - 0.175, walk_z), Vector3(HALF - EDGE, 0.35, walk)); Build.rail(self, Vector3(s * (EDGE + 0.07), UP, walk_z), Vector2(0.12, walk))
		Build.solid(self, Vector3(s * (HALF + 0.25), 8.6, mid), Vector3(0.5, 2.6, long))
	for e: Array in [[z_near, PI, 0.2], [z_far, 0.0, -0.2]]:
		var w := _put("end_wall", Vector3(0, 0, e[0]), e[1]); var at := w.find_child("sign", true, false) as Node3D; var l := Build.label(str(data.get("title", "The Mall")).to_upper(), plain, 5.4, 0.6, Color.html("ffd98a"), 1.1); l.position = (at.position if at else Vector3(0, 3.7, 0.12)) + Vector3(0, 0, 0.03); w.add_child(l); _clock(w, Vector3(0, 6.6, 0.306))
		Build.solid(self, Vector3(0, 5, e[0] + e[2] * 0.65), Vector3(HALF * 2 + 1, 10, 0.5)); Build.solid(self, Vector3(0, 6.6, e[0] - e[2]), Vector3(1.9, 1.9, 0.5))      # the wall and its clock
		for s: float in [-1.0, 1.0]: Build.solid(self, Vector3(s * 5.68, UP * 0.5, e[0] - e[2] * 0.72), Vector3(0.74, UP - 0.02, 0.29))      # its two pilasters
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
	for q: Array in [[-HALF, -EDGE - 0.12, z_near, front - 0.1], [EDGE + 0.12, HALF, z_near, front - 0.1], [-HALF, HALF, front - 0.1, z_far]]:
		var u := MeshInstance3D.new(); var up := PlaneMesh.new(); up.size = Vector2(q[1] - q[0], q[2] - q[3]); u.mesh = up; u.position = Vector3((q[0] + q[1]) * 0.5, UP + LIP, (q[2] + q[3]) * 0.5); u.material_override = tiles; add_child(u)

# ---------------------------------------------------------------- the far end: escalators, lift, landing

func _far_end() -> void:
	var front := z_far + LAND; _put("landing", Vector3(0, 0, front))
	Build.solid(self, Vector3(0, UP - 0.175, front - LAND * 0.5), Vector3(HALF * 2, 0.35, LAND)); Build.rail(self, Vector3(-2.76, UP, front - 0.05), Vector2(2.1, 0.12))
	for x: float in [-1.67, 1.75, 3.8]: Build.rail(self, Vector3(x, UP, front - 0.14 if x > 3.0 else front - 0.05), Vector2(0.12, 0.12))
	for s: float in [-1.0, 1.0]: Build.post(self, Vector3(s * 5.4, 0, front - 0.5), 0.32, 4.3)
	var ride := Ride.new(); add_child(ride); ride.position = Vector3(0, 0, front + Ride.LONG); ride.setup(host)
	var lift := Lift.new(); lift.position = Vector3(2.8, 0, front + 0.98); add_child(lift); lift.setup(host); Build.shade(self, Vector3(2.8, UNDER, front + 0.98), Vector2(2.1, 2.1), 0.35)

# ---------------------------------------------------------------- furniture

func _furniture() -> void:
	var fz := -6.0 - BAY * minf(1, rows - 1)
	_put("fountain", Vector3(0, 0, fz)); Build.shade(self, Vector3(0, 0, fz), Vector2(5.4, 5.4)); Build.post(self, Vector3(0, 0, fz), 2.5, 0.52); Build.post(self, Vector3(0, 0, fz), 0.45, 3.2); Build.post(self, Vector3(0, 1.29, fz), 1.12, 0.36); Build.post(self, Vector3(0, 2.11, fz), 0.77, 0.34)
	for m: MeshInstance3D in find_children("water*", "MeshInstance3D", true, false):
		var w := ShaderMaterial.new(); w.shader = preload("res://mall/shaders/water.gdshader"); m.material_override = w
	for s: float in [-1.0, 1.0]:
		for at: Vector2 in [Vector2(5.4, 4.4), Vector2(4.9, z_far + 12.0)]: _put("planter_palm", Vector3(s * at.x, 0, at.y), s * 0.7 + at.y); Build.post(self, Vector3(s * at.x, 0, at.y), 0.74, 0.62); Build.post(self, Vector3(s * at.x, 0, at.y), 0.18, 3.0); Build.shade(self, Vector3(s * at.x, 0, at.y), Vector2(1.7, 1.7))
		_bench(Vector3(s * 2.6, 0, fz + 5.0), -s * PI / 2); _bench(Vector3(s * 6.3, UP, fz - 1.0 - BAY * 1.5), -s * PI / 2)
		for dz: float in [3.3, -3.6]: _put("lamp", Vector3(s * 3.4, 0, fz + dz)); Build.post(self, Vector3(s * 3.4, 0, fz + dz), 0.2, 3.0); Build.shade(self, Vector3(s * 3.4, 0, fz + dz), Vector2(0.6, 0.6))
		_low(Vector3(s * 6.2, 0, 1.6), PI / 2); _low(Vector3(s * 5.9, UP, 2.0), 0.0); _bin(_put("bin", Vector3(s * 6.3, 0, -0.6))); Build.post(self, Vector3(s * 6.3, 0, -0.6), 0.3, 0.9)
	_pretzels(_put("cart", Vector3(-4.6, 0, fz - 4.4), 0.9)); _wishes(fz); Build.solid(self, Vector3(-4.6, 0.7, fz - 4.4), Vector3(1.8, 1.4, 1.0), Vector3(0, 0.9, 0)); Build.shade(self, Vector3(-4.6, 0, fz - 4.4), Vector2(2.1, 1.6))
	var colors := [{"main": "0f7f86", "accent": "f2b84b"}, {"main": "e2608f", "accent": "fffaf1"}, {"main": "2d2438", "accent": "d9a441"}]
	for i in rows: _put("banner", Vector3(0, 8.9, -2.0 - BAY * i), 0.0, colors[i % 3])
	_directory(Vector3(4.5, 0, -0.5))

func _bench(p: Vector3, turn: float) -> void: host.add_seat(_put("bench", p, turn), [Vector3(-0.45, 0.48, 0), Vector3(0.45, 0.48, 0)]); Build.solid(self, p + Vector3(0, 0.23, 0), Vector3(1.9, 0.46, 0.6), Vector3(0, turn, 0)); Build.shade(self, p, Vector2(0.9, 2.1))
# ---------------------------------------------------------------- things to use

func _bin(b: Node3D) -> void:
	host.add_target({"id": "bin", "node": b, "at": Vector3(0, 0.9, 0), "reach": 2.3, "aim": 0.85, "title": "Bin", "text": "", "verb": "", "takes": ["can", "pretzel"], "take_verb": "throw it away", "take_act": func() -> void: host.discard(b.to_global(Vector3(0, 0.75, 0))); host.sound("thud", b)})

## Take a pretzel, three bites, and a new one lies in the cart a little later.
func _pretzels(cart: Node3D) -> void:
	var like := cart.find_child("pretzel_1", true, false) as Node3D; if like: var one: Node3D = like.duplicate(); host.makers["pretzel"] = func(_v: int) -> Node3D: return one.duplicate(); tree_exiting.connect(one.free)
	for i in range(1, 7): Build.moves(cart.find_child("pretzel_%d" % i, true, false))
	var give := func() -> void:
		for i in range(1, 7):
			var z := cart.find_child("pretzel_%d" % i, true, false) as Node3D
			if z == null or not z.visible: continue
			var from := z.get_parent(); var was := z.transform; var left := [3]
			var back := func(_n: Node3D) -> void: if z.get_parent() != from: z.reparent(from, false)
			var spent := func(n: Node3D) -> void: back.call(n); z.transform = was; z.visible = false; get_tree().create_timer(20.0).timeout.connect(func() -> void: z.visible = true)
			var bite := func() -> void:
				left[0] -= 1; host.sound("bite", z)
				if left[0] > 0: create_tween().tween_property(z, "scale", z.scale * 0.8, 0.15)
				else: host.tell("All gone. Delicious."); spent.call(host.let_go())
			host.take({"id": "pretzel", "kind": "pretzel", "node": z, "title": "Pretzel", "verb": "take a bite", "act": bite, "spent": spent, "drop": {"kind": "pretzel", "variant": 1}, "size": 0.36, "pose": Transform3D(Basis.from_euler(Vector3(1.0, 0.3, 0)), Vector3(0.15, -0.13, -0.36))}); return
		host.tell("Sold out. The next ones are in the oven.")
	host.add_target({"id": "pretzels", "node": cart, "at": Vector3(0, 1.3, 0.3), "reach": 2.8, "title": "Pretzels", "text": "Still warm. Help yourself.", "verb": "take one", "act": give, "takes": ["pretzel"], "take_verb": "put it back", "take_act": host.put_back})

func _wishes(fz: float) -> void:
	var last := [0]; var toss := func() -> void:
		if Time.get_ticks_msec() - last[0] < 1200: return
		last[0] = Time.get_ticks_msec(); var coin := MeshInstance3D.new(); Build.moves(coin); var d := CylinderMesh.new(); d.top_radius = 0.022; d.bottom_radius = 0.022; d.height = 0.005; d.radial_segments = 10; d.rings = 1; coin.mesh = d; coin.material_override = Build.mat("brass"); add_child(coin)
		var cam: Camera3D = host.walker.cam; var from := to_local(cam.global_position + cam.global_basis * Vector3(0.1, -0.15, -0.3)); var way := Vector2(from.x, from.z - fz).normalized() * randf_range(0.9, 1.7); var to := Vector3(way.x, 0.42, fz + way.y); var t := create_tween()
		t.tween_method(func(k: float) -> void: coin.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.7, 0); coin.rotation = Vector3(k * 23.0, k * 5.0, 0), 0.0, 1.0, 0.75); t.tween_callback(func() -> void: host.sound("splash", coin); host.tell("Make a wish.")); t.tween_property(coin, "position:y", 0.2, 0.8); t.tween_callback(coin.queue_free)
	host.add_target({"id": "fountain", "node": self, "at": Vector3(0, 0.7, fz), "reach": 4.3, "aim": 0.8, "title": "Fountain", "text": "", "verb": "toss a coin", "act": toss})

## Picked on the board: straight to that shop's door.
func chosen(id: String) -> void:
	if fronts.has(id) and host.has_method("outside"): host.blink(func() -> void: host.outside(id))

func _low(p: Vector3, turn: float) -> void: _put("planter_low", p, turn); Build.solid(self, p + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 0.8), Vector3(0, turn, 0)); Build.shade(self, p, Vector2(1.0, 2.6) if turn != 0.0 else Vector2(2.6, 1.0))

func _directory(p: Vector3) -> void:
	var d := _put("directory", p, -0.8); Build.solid(self, p + Vector3(0, 1.1, 0), Vector3(1.3, 2.2, 0.5), Vector3(0, -0.8, 0)); Build.shade(self, p, Vector2(1.4, 0.9))
	host.add_target({"id": "directory", "node": d, "at": Vector3(0, 1.4, 0.1), "reach": 2.8, "title": "Where to?", "text": "", "verb": "pick a shop", "act": func() -> void: if host.js: host.js.choose("Where to?", JSON.stringify(data.get("shops", []).map(func(s: Dictionary) -> Dictionary: return {"id": s.id, "title": s.name, "sub": s.tagline, "group": "On both floors" if s.get("floors", [1]).size() > 1 else "Upstairs" if s.get("floors", [1]).has(2.0) else "Ground floor"})))})
	var at := d.find_child("face", true, false) as Node3D; var board := Node3D.new(); d.add_child(board); board.position = at.position if at else Vector3(0, 1.3, 0.12); board.rotation.x = -0.14
	var y := 0.6
	for f in [2, 1]:
		var head := Build.label("UPSTAIRS" if f == 2 else "GROUND FLOOR", plain, 0.8, 0.075, Color.html("f2b84b")); head.position = Vector3(0, y, 0.02); board.add_child(head); y -= 0.13
		for s: Dictionary in data.get("shops", []):
			if not float(f) in s.get("floors", [1.0]) or y < -0.66: continue
			var n := Build.label(s.name + (" (soon)" if s.soon else ""), plain, 0.92, 0.09, Color.html("fffaf1")); n.position = Vector3(0, y, 0.02); board.add_child(n); y -= 0.15
		y -= 0.07
