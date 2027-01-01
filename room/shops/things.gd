extends Node3D
## What one can use in the hall: pretzels, drinks, the fountain, bins, the directories and everything to sit on. The looks come from
## parts/things and parts/living; what it does is as it always was in the mall.

const Build := preload("res://kit/build.gd")
const Shapes := preload("res://shapes.gd")
const Fun := preload("res://shops/fun.gd")
const DIR := "res://parts/things/"
var m: Node3D
var host: Node3D
var kit: RefCounted

func build(mall: Node3D) -> void:
	m = mall; host = m.host; name = "Things"; m.add_child(self); kit = load(DIR + "kit.gd").new(); var with := {}; for k: String in ["wood", "plaster", "stone", "brass", "dark_metal", "glass", "lamp", "ink", "boards", "paving"]: with[k] = m.hall.paint(k)
	kit.mount(self, with); for k: String in kit.mats: if kit.mats[k] is StandardMaterial3D: Shapes.even(kit.mats[k])
	for r: Dictionary in kit.locations:
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(r.yaw)), Vector3(r.at[0], r.at[1], r.at[2]))
		if r.has("solid"): m.stop(at * Transform3D(Basis.IDENTITY, Vector3(0, float(r.solid[1]) * 0.5, 0)), Vector3(r.solid[0], r.solid[1], r.solid[2]))
		else: for c: Array in r.cylinders_radius_foot_height: Build.post(m.solid, at.origin + Vector3(0, c[1], 0), c[0], c[2])
	host.makers.merge(kit.makers(), true); _pretzels(kit.fixtures.cart); _wishes(kit.fixtures.fountain); _drinks(kit.fixtures.soda)
	for p: Vector3 in m.living.spots_of("waste"): _bin(p)
	for s: Array in m.living.seats(): var n := Node3D.new(); add_child(n); n.global_transform = s[0]; host.add_seat(n, s[1], s[2])
	for t: Transform3D in m.hall.stands: _directory(t)

func day(d: float) -> void: kit.sunlight(d)

func _slow(what: Callable, from: float, to: float, secs := 0.25) -> void: create_tween().tween_method(what, from, to, secs).set_trans(Tween.TRANS_SINE)

func _bin(p: Vector3) -> void:
	var b := Node3D.new(); add_child(b); b.position = p
	host.add_target({"id": "bin", "node": b, "at": Vector3(0, 0.85, 0), "reach": 2.3, "aim": 0.85, "title": "Bin", "text": "", "verb": "", "takes": ["can", "pretzel"], "take_verb": "throw it away", "take_act": func() -> void: host.discard(b.to_global(Vector3(0, 0.7, 0))); host.sound("thud", b)})

## Take a pretzel, three bites, and a new one lies in the cart a little later.
func _pretzels(cart: Node3D) -> void:
	var give := func() -> void:
		for i in range(1, 7):
			var z: Node3D = kit.parts["pretzel_%d" % i]
			if not z.visible or z.get_parent() != cart and host.walker.cam.is_ancestor_of(z): continue
			var from := z.get_parent(); var was: Transform3D = kit.rests["pretzel_%d" % i]; var left := [3]
			var spent := func(n: Node3D) -> void: if n.get_parent() != from: n.reparent(from, false)
			var done := func(n: Node3D) -> void: spent.call(n); z.transform = was; z.visible = false; kit.sync_trays(); get_tree().create_timer(20.0).timeout.connect(func() -> void: z.visible = true; kit.sync_trays())
			var bite := func() -> void:
				left[0] -= 1; host.sound("bite", z)
				if left[0] > 0: create_tween().tween_property(z, "scale", z.scale * 0.8, 0.15)
				else: host.tell("All gone. Delicious."); done.call(host.let_go())
			_slow(kit.lid, 0.0, 1.0); get_tree().create_timer(0.7).timeout.connect(func() -> void: _slow(kit.lid, 1.0, 0.0, 0.5); kit.sync_trays())
			host.take({"id": "pretzel", "kind": "pretzel", "node": z, "title": "Pretzel", "verb": "take a bite", "act": bite, "spent": done, "gone": kit.sync_trays, "drop": {"kind": "pretzel", "variant": 1}, "size": 0.36, "pose": Transform3D(Basis.from_euler(Vector3(1.0, 0.3, 0)), Vector3(0.15, -0.13, -0.36))}); return
		host.tell("Sold out. The next ones are in the oven.")
	host.add_target({"id": "pretzels", "node": cart, "at": Vector3(0, 1.3, 0.3), "reach": 2.8, "title": "Pretzels", "text": "Still warm. Help yourself.", "verb": "take one", "act": give, "takes": ["pretzel"], "take_verb": "put it back", "take_act": host.put_back})

func _drinks(machine: Node3D) -> void:
	var f := Fun.new(); machine.add_child(f); f.setup(host, "soda", machine); host.makers.merge(kit.makers(), true)
	for t: Dictionary in host.targets: if t.get("id", "") == "soda" and t.node == f: var can: Callable = t.act; t.act = func() -> void: _slow(func(k: float) -> void: kit.vend(k, k), 0.0, 1.0, 0.15); can.call(); get_tree().create_timer(0.7).timeout.connect(func() -> void: _slow(func(k: float) -> void: kit.vend(k, k), 1.0, 0.0))

func _wishes(f: Node3D) -> void:
	var last := [0]; var toss := func() -> void:
		if Time.get_ticks_msec() - last[0] < 1200: return
		last[0] = Time.get_ticks_msec(); var coin := MeshInstance3D.new(); var d := CylinderMesh.new(); d.top_radius = 0.022; d.bottom_radius = 0.022; d.height = 0.005; d.radial_segments = 10; d.rings = 1; coin.mesh = d; coin.material_override = m.hall.paint("lamp"); f.add_child(coin)
		var cam: Camera3D = host.walker.cam; var from := f.to_local(cam.global_position + cam.global_basis * Vector3(0.1, -0.15, -0.3)); var way := Vector2(from.x, from.z).normalized() * randf_range(0.9, 1.7); var to := Vector3(way.x, 0.42, way.y); var t := create_tween()
		t.tween_method(func(k: float) -> void: coin.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.7, 0); coin.rotation = Vector3(k * 23.0, k * 5.0, 0), 0.0, 1.0, 0.75); t.tween_callback(func() -> void: host.sound("splash", coin); host.tell("Make a wish.")); t.tween_property(coin, "position:y", 0.2, 0.8); t.tween_callback(coin.queue_free)
	host.add_target({"id": "fountain", "node": f, "at": Vector3(0, 0.7, 0), "reach": 4.3, "aim": 0.8, "title": "Fountain", "text": "", "verb": "toss a coin", "act": toss})

func _directory(t: Transform3D) -> void:
	var n := Node3D.new(); add_child(n); n.transform = t; var list: Array = m.shop_list.map(func(s: Dictionary) -> Dictionary: return {"id": s.id, "title": s.name, "sub": s.tagline, "group": "Shops"})
	for k: Array in [["lounge", "A lounge with a fireplace", "To sit down"], ["lounge2", "The upstairs lounge", "To sit down"], ["bathrooms", "Bathrooms", ""], ["lockers", "Lockers", ""], ["lifts", "The lifts", ""], ["start", "The entry", ""]]: if m.spots.has(k[0]): list.append({"id": "spot:" + k[0], "title": k[1], "sub": k[2], "group": "In the building"})
	host.add_target({"id": "directory", "node": n, "at": Vector3(0, 1.5, 0.1), "reach": 2.8, "title": "Where to?", "text": "", "verb": "pick a place", "act": func() -> void: if host.js: host.js.choose("Where to?", JSON.stringify(list))})
