extends RefCounted
## What is inside the tiles: the entry and the forest, and every shop as an empty room of its real size. `m` is the mall (mall.gd).

const Build := preload("res://kit/build.gd")
const Shapes := preload("res://shapes.gd")
const Escalator := preload("res://escalator.gd")

var m: Node3D

func furnish(mall: Node3D) -> void:
	m = mall; m.s.on = false; _entry(); _stables(); _arcade(); _gallery(); _offices(); _lockers(); m.s.on = true      # all of it only to bump into: what one sees comes from look_*.gd

func _first(id: String) -> int: return int(m.P[id].tiles[0])

# ---------------------------------------------------------------- the entry and what is outside

func _entry() -> void:
	var e: Dictionary = m.P.entry; var i := _first("entry"); var fr: Transform3D = m.frame(m.tile(i)); var z := -float(e.doors_at); var part := "entry 1"; var w: Array = m.reach(fr, i, i, z); var gap := 1.9; var yaw := fr.basis.get_euler().y
	m.block(fr, w[0], w[1], z - 0.08, z + 0.08, 3.0, m.CLEAR, m.tint("entry"), part, "t"); m.word(fr, Vector3(0, 4.1, z - 0.1), "The Mall", 0.9, 8.0, m.DARK, PI); m.word(fr, Vector3(0, 4.1, z + 0.1), "Way out", 0.6, 6.0, m.DARK)
	for x: float in [-1.0, 1.0]:
		var far: float = absf(w[1] if x > 0 else w[0]); m.pane(fr, x * gap, x * far, z, 0.0, 3.0, part)
		for k in 3: var q := lerpf(gap, far, k / 3.0); m.block(fr, x * q - 0.05, x * q + 0.05, z - 0.06, z + 0.06, 0.0, 3.0, m.DARK, part, "tb", false)
	m.mouth = fr * Vector3(0, 0, z); m.spots["start"] = [fr * Vector3(0, 0.05, -float(e.start_at)), yaw + PI]; m.titles["start"] = "The entry"
	# a forecourt, closed off by a hedge
	var d := float(e.forecourt); var out := Transform3D(fr.basis, fr * Vector3(0, 0, -m.DEEP)); var x0 := absf(m.reach(fr, i, i, -m.DEEP)[0]) + 0.6; var hedge: Color = m.GREEN.darkened(0.12)
	m.s.fan([out * Vector3(-x0, -0.02, 0.0), out * Vector3(x0, -0.02, 0.0), out * Vector3(x0, -0.02, -d), out * Vector3(-x0, -0.02, -d)], Color("d9cfb8"), "outside", false, Vector3.UP); m.block(out, -x0 - 1.4, x0 + 1.4, -d - 1.6, -d, 0.0, 2.3, hedge, "outside", "b")
	m.stop(out * Transform3D(Basis.IDENTITY, Vector3(0, 4.0, -d - 0.8)), Vector3(x0 * 2.0 + 2.8, 8.0, 1.6))
	for x: float in [-1.0, 1.0]: m.block(out, x * x0, x * (x0 + 1.4), -d, 0.4, 0.0, 2.3, hedge, "outside", "b"); m.stop(out * Transform3D(Basis.IDENTITY, Vector3(x * (x0 + 0.7), 4.0, -d * 0.5)), Vector3(1.4, 8.0, d + 1.0))

# ---------------------------------------------------------------- the shops

func _stables() -> void:
	var a := int(m.P.horses.tiles[0]); var b := int(m.P.horses.tiles[1]); var fr: Transform3D = m.frame(m.C.two_tile_shops.horses); var r: Dictionary = m.P.horses.room; var z0 := -float(m.M.tile.front_depth); var z1 := z0 - float(r.depth); var w := float(r.width) * 0.5; var h: float = r.height; var part := "horses 1"; var c: Color = m.tint("horses"); var t := 0.2
	var dw := float(r.door[0]) * 0.5; var far: Array = m.reach(fr, a, b, z0); var e: Array[float] = [far[0], float(r.doors[0]) - dw, float(r.doors[0]) + dw, float(r.doors[1]) - dw, float(r.doors[1]) + dw, far[1]]; var arch := float(r.arch[0]) * 0.5; var s0 := z0 - float(r.split[0]); var s1 := z0 - float(r.split[1])
	for k in [0, 2, 4]: m.block(fr, e[k], e[k + 1], z0 - t, z0, 0.0, m.CLEAR, c, part, "tb")
	for k in [1, 3]: m.block(fr, e[k], e[k + 1], z0 - t, z0, r.door[1], m.CLEAR, c, part, "t")
	for x: float in [-1.0, 1.0]: m.block(fr, x * w, x * (w + t), z1 - t, z0 - t, 0.0, h, c.lightened(0.3), part, "tb"); m.block(fr, x * arch, x * w, s1, s0, 0.0, h, c, part, "tb")
	m.block(fr, -arch, arch, s1, s0, r.arch[1], h, c, part, "t"); m.block(fr, -w, w, z1 - t, z1, 0.0, h, c, part, "tb"); m.block(fr, -w - t, w + t, z1 - t, z0 - t, h, h + 0.2, m.CEILING, part)
	m.word(fr, Vector3(0, float(r.arch[1]) + 0.45, s0 + 0.02), "The Collection", 0.4, 4.6, m.DARK); m.word(fr, Vector3(0, 3.3, z0 - t - 0.02), "The Holopads", 0.4, 4.6, m.DARK, PI)
	var from := -float(m.DEEP) + 1.2; m.s.fan([fr * Vector3(-w - t, 0.004, from), fr * Vector3(w + t, 0.004, from), fr * Vector3(w + t, 0.004, z1 - t), fr * Vector3(-w - t, 0.004, z1 - t)], c, part, false, Vector3.UP)
	# the outer walls of its two tiles, up to where the room goes on
	for k: Array in [[m.tile(a).back_a, m.tile(a).back_b], [m.tile(b).back_b, m.tile(b).back_a]]: var p: Vector3 = m.at(k[0]); var q: Vector3 = m.at(k[1]); var px := absf((fr.affine_inverse() * p).x); var qx := absf((fr.affine_inverse() * q).x); m.wall(p, p.lerp(q, (px - w - t) / (px - qx)), 0.2, m.CLEAR, m.WALL, part)

func _arcade() -> void:
	var z: Dictionary = m.P.arcade.stand_sizes
	for t: Dictionary in m.C.arcade.things:
		if t.has("in") or t.form == "table": continue      # the machines come with the shop's contents
		var fr: Transform3D = m.frame(m.C.two_tile_shops.arcade, int(t.floor)); var part := "arcade %d" % int(t.floor)
		var lo := Vector2(minf(t.box[0][0], t.box[1][0]), minf(t.box[0][1], t.box[1][1])); var hi := Vector2(maxf(t.box[0][0], t.box[1][0]), maxf(t.box[0][1], t.box[1][1])); var mid := Vector3((lo.x + hi.x) * 0.5, 0, (lo.y + hi.y) * 0.5)
		# a hole in the upper floor, with its edge and its railing; the escalator's stays open where one steps off
		var up: Transform3D = m.frame(m.C.two_tile_shops.arcade, 2); var c: Array[Vector3] = [Vector3(lo.x, 0, lo.y), Vector3(hi.x, 0, lo.y), Vector3(hi.x, 0, hi.y), Vector3(lo.x, 0, hi.y)]; var down := Vector3(0, -m.SLAB, 0)
		for k in 4:
			var a := up * c[k]; var b := up * c[(k + 1) % 4]; var out: Vector3 = up.basis * ((c[k] + c[(k + 1) % 4]) * 0.5 - mid).normalized() * 0.06; m.s.quad(a, b, b + down, a + down, m.WHITE, "arcade 2")
			m.stop(Transform3D(Basis(Vector3.UP, atan2(-(b - a).z, (b - a).x)), (a + b) * 0.5 + down * 0.5 + out * 0.2), Vector3(a.distance_to(b), m.SLAB - 0.04, 0.02))
			if t.form != "ride" or k != 0: m.rail(a + out, b + out, "arcade 2")
		if t.form == "ride": _ride(fr, lo, hi, z, part)
	var g: Transform3D = m.frame(m.tile(_first("arcade")), 2); m.spots["arcade2"] = [g * Vector3(0, 0.05, 2.6), g.basis.get_euler().y]

## The arcade's own pair: the same part as in the hall, with a straight path.
func _ride(fr: Transform3D, lo: Vector2, hi: Vector2, z: Dictionary, part: String) -> void:
	var half := float(z.ride_wide) * 0.25; var mid := (lo.x + hi.x) * 0.5; var plate := float(z.ride_plate)
	for lane: float in [1.0, -1.0]:
		var r := Escalator.new(); m.add_child(r); r.transform = fr * Transform3D(Basis.IDENTITY, Vector3(mid + lane * half, 0, hi.y)); r.name = "Arcade escalator %s" % ("up" if lane > 0 else "down"); m.rides.append(r)
		r.setup(m.host, {"path": [{"line": m.C.arcade.ride_length}], "rise": m.UP, "flat": plate, "step_half": half - 0.24, "half": half, "rail_at": half - 0.13, "newel": 0.3, "speed": m.M.escalators.speed, "up": lane > 0, "tint": Color("c5dccb") if lane > 0 else Color("ecd2bd")})
	var under := (float(m.M.limits.head_room) + 0.61) / float(m.UP) * (hi.y - lo.y - 2.0 * plate) + plate; var from := plate + 1.6 / float(m.UP) * (hi.y - lo.y - 2.0 * plate); m.block(fr, lo.x + 0.02, hi.x - 0.02, hi.y - under, hi.y - from, 0.0, 0.9, Color("a893cf"), part, "b")

func _gallery() -> void:
	var i := _first("gallery"); var fr: Transform3D = m.frame(m.tile(i)); var g: Dictionary = m.P.gallery.extension; var part := "gallery 1"; var c: Color = m.tint("gallery"); var h: float = g.height; var hall: float = g.hall_half; var t: float = g.wall; var w := float(g.width) * 0.5; var z0 := -float(m.DEEP); var z1 := z0 - float(g.depth); var wide: Array = m.reach(fr, i, i, z0 + 0.3); var pale := c.lightened(0.2)
	m.block(fr, -hall, hall, z0, z0 + m.HALF * 2.0, h, m.CLEAR, c, part, "t"); m.s.fan([fr * Vector3(-w, 0, z0), fr * Vector3(w, 0, z0), fr * Vector3(w, 0, z1), fr * Vector3(-w, 0, z1)], c, part, false, Vector3.UP); m.block(fr, -w, w, z1, z0, h, h + 0.2, m.CEILING, part); m.block(fr, -hall - t, hall + t, z1, z1 + t, 0.0, h, c, part, "tb")
	for side: Array in [[-1.0, g.left], [1.0, g.right]]:
		var x: float = side[0]; var z := z0 - float(g.first); var a := z0; m.block(fr, x * hall, wide[1] if x > 0 else wide[0], z0, z0 + m.HALF * 2.0, 0.0, m.CLEAR, c, part, "tb"); m.block(fr, x * (hall + t), x * w, z, z + t, 0.0, h, pale, part, "tb")
		for long: float in side[1]:
			var mid := z - long * 0.5; var d := float(g.door[0]) * 0.5; m.block(fr, x * hall, x * (hall + t), mid + d, a, 0.0, h, c, part, "tb"); m.block(fr, x * hall, x * (hall + t), mid - d, mid + d, g.door[1], h, c, part, "t"); a = mid - d
			m.block(fr, x * (w - 0.15), x * w, z - long - t, z, 0.0, h, pale, part, "tb"); m.block(fr, x * (hall + t), x * (w - 0.15), z - long - t, z - long, 0.0, h, pale, part, "tb")
			for k in int(long / 2.6): m.block(fr, x * (w - 0.2), x * (w - 0.15), z - 1.0 - k * 2.6 - 1.5, z - 1.0 - k * 2.6, 1.0, 2.2, Color("8f7f86"), part, "", false)
			z -= long + t
		m.block(fr, x * hall, x * (hall + t), z1 + t, a, 0.0, h, c, part, "tb"); m.block(fr, x * 0.2, x * 1.2, -12.5, -11.7, 0.0, 0.45, m.WOOD, part, "b")

func _offices() -> void:
	var fr: Transform3D = m.frame(m.tile(_first("offices"))); var w := float(m.P.offices.hallway[0]) * 0.5; var z := -float(m.P.offices.hallway[1]); var part := "offices 1"; var c: Color = m.tint("offices")
	for x: float in [-1.0, 1.0]: m.block(fr, x * w, x * (w + 0.15), z - 0.15, -0.2, 0.0, m.CLEAR, c, part, "tb")
	m.block(fr, -w, w, z - 0.15, z, 0.0, m.CLEAR, c, part, "tb"); m.block(fr, -0.55, 0.55, z, z + 0.05, 0.0, 2.2, m.WOOD.darkened(0.25), part, "b", false); m.block(fr, 0.35, 0.45, z + 0.05, z + 0.11, 1.0, 1.06, m.DARK, part, "", false); m.block(fr, -w, w, z, -0.2, 3.0, 3.05, m.CEILING, part, "", false)
	m.word(fr, Vector3(0, 2.55, z + 0.02), "Corporate offices", 0.3, 2.7, m.DARK); m.word(fr, Vector3(0, 1.5, z + 0.06), "Locked", 0.12, 0.8, m.WHITE)

func _lockers() -> void:      # its back wall; the rest comes with the models (look_rooms.gd)
	var i := _first("lockers"); var fr: Transform3D = m.frame(m.tile(i)); var deep := float(m.P.lockers.room.depth); var wide: Array = m.reach(fr, i, i, -deep); m.block(fr, wide[0], wide[1], -deep - 0.15, -deep, 0.0, m.CLEAR, m.WALL, "lockers 1", "tb")
