extends Node3D
## The bathrooms of one floor: doors that open and close by hand, taps and hand dryers. Its frame is the bathrooms' own (layout: computed.bathrooms).
## It moves the instances that are drawn already: `many` has the MultiMesh of every model by name, `rows` is fit.json.
##
## Nobody gets stuck: nothing can be locked, every door opens from both sides, and a door is only solid while it stands still and nobody
## stands in it. Whoever is in its way while it moves is passed by it, and it becomes solid when they have stepped out of it.

const Shapes := preload("res://shapes.gd")
const DOORS := {"stall_door": ["Stall", -1.5, 0.734], "accessible_door": ["Accessible stall", -1.5, 1.046], "family_door": ["Family room", 1.48, 1.086]}      # title, how far open, how wide
const SECONDS := 0.5
const THICK := 0.05

var host: Node3D
var doors: Array[Dictionary] = []    # {at, closed, now, goal, open, wide, mesh, i, lever, lever_i, body, t}
var busy: Array[Dictionary] = []     # the ones that move, or wait for someone to step aside
var taps: Array[Dictionary] = []
var _lever: MultiMesh

func setup(h: Node3D, many: Dictionary, rows: Array) -> void:
	host = h; _lever = many.lever; var count := {}; var frames := []; var poses: Array = []; var levers := {}
	for i in rows.size():
		var r: Array = rows[i]; if r[0] in ["stall_frame", "accessible_frame"]: frames.append(r)
		if r[0] == "lever": levers[int(r[8])] = [count.get("lever", 0), r]
		poses.append([r, count.get(r[0], 0)]); count[r[0]] = poses[-1][1] + 1
	for i in rows.size():
		var r: Array = rows[i]; var n: int = poses[i][1]
		if DOORS.has(r[0]): _door(r, n, many[r[0]], levers.get(i, []), frames)
		elif r[0] == "tap": _tap(r)
		elif r[0] == "dryer": _dryer(r)

func _door(r: Array, n: int, mesh: MultiMesh, lever: Array, frames: Array) -> void:
	var at := Vector3(r[1], r[2], r[3]); var closed := 0.0; var k: Array = DOORS[r[0]]
	if r[0] != "family_door":      # shut, it lies in its frame: the nearest one
		var near := INF; for f: Array in frames: var d := Vector2(f[1] - r[1], f[3] - r[3]).length(); if d < near: near = d; closed = f[4]
	var d := {"at": at, "closed": closed, "now": angle_difference(closed, float(r[4])), "open": k[1], "wide": k[2], "mesh": mesh, "i": n, "lever_i": lever[0] if not lever.is_empty() else -1, "lever": Vector3(lever[1][1], lever[1][2], lever[1][3]) if not lever.is_empty() else Vector3.ZERO}
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(k[2], 2.05, THICK); c.shape = s; c.position = Vector3(k[2] * 0.5, 1.03, 0); b.add_child(c); add_child(b); d.body = b; d.shape = c; d.goal = d.now
	var t := {"id": "%s:%s:%d" % [r[0], name, n], "node": b, "at": Vector3(k[2] * 0.62, 1.15, 0), "reach": 1.9, "aim": 0.78, "title": k[0], "text": "", "verb": "", "act": _push.bind(d)}; d.t = t; _show(d); _name(d); host.add_target(t); doors.append(d)

func _name(d: Dictionary) -> void: d.t.verb = "close the door" if absf(d.goal) > 0.7 else "open the door"
func _push(d: Dictionary) -> void:
	d.goal = 0.0 if absf(d.goal) > 0.7 else float(d.open); _name(d); (d.shape as CollisionShape3D).set_deferred("disabled", true); host.sound("swish", d.body, -20.0)
	if not busy.any(func(x: Dictionary) -> bool: return is_same(x, d)): busy.append(d)

func _show(d: Dictionary) -> void:
	var t := Transform3D(Basis(Vector3.UP, d.closed + d.now), d.at); d.mesh.set_instance_transform(d.i, t); d.body.transform = t
	if d.lever_i >= 0: _lever.set_instance_transform(d.lever_i, t * Transform3D(Basis.IDENTITY, d.lever))

## Does the visitor stand where this door is?
func _in_it(d: Dictionary) -> bool:
	var p: Vector3 = (d.body as Node3D).global_transform.affine_inverse() * host.walker.global_position; if p.y > 2.2 or p.y < -1.9: return false
	return Vector2(p.x - clampf(p.x, 0.0, d.wide), p.z).length() < 0.3 + THICK * 0.5 + 0.005

func _physics_process(dt: float) -> void:
	for d: Dictionary in busy.duplicate():
		if d.now != d.goal:
			d.now = move_toward(d.now, d.goal, absf(d.open) / SECONDS * dt); _show(d)
			if d.now == d.goal: host.sound("clunk" if d.goal == 0.0 else "thud", d.body, -18.0)
		elif not _in_it(d): (d.shape as CollisionShape3D).disabled = false; busy.erase(d)

# ---------------------------------------------------------------- water and warm air

static var _water: Material
static var _noise := {}
## A second of water or of air, over and over. The kit's own noises are all short.
static func noise(what: String) -> AudioStreamWAV:
	if _noise.has(what): return _noise[what]
	var n := 22050; var b := PackedByteArray(); b.resize(n * 2); var rng := RandomNumberGenerator.new(); rng.seed = 5; var v := PackedFloat32Array(); v.resize(n + 2000); var low := 0.0; var low2 := 0.0
	for i in v.size(): var x := rng.randf_range(-1, 1); low += (x - low) * (0.45 if what == "water" else 0.1); low2 += (low - low2) * (0.06 if what == "water" else 0.02); v[i] = (low - low2) * (0.8 if what == "water" else 2.2)
	for i in n: var k := clampf(i / 2000.0, 0.0, 1.0); b.encode_s16(i * 2, int(clampf(v[i] * k + v[i + n] * (1.0 - k) if i < 2000 else v[i], -1, 1) * 12000.0))      # its end runs into its beginning
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = b; w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = n; _noise[what] = w; return w

func _runs(at: Transform3D, what: String, secs: float, t: Dictionary, on: String, off: String, seen: Node3D) -> void:
	var n := Node3D.new(); add_child(n); n.transform = at; if seen: n.add_child(seen); seen.visible = false
	var s := {"t": t, "left": 0.0, "seen": seen, "node": n, "voice": null, "off": off}; t.node = n; t.verb = off; taps.append(s)
	t.act = func() -> void:
		if s.left > 0.0: s.left = 0.001; return
		s.left = secs; t.verb = on; if seen: seen.visible = true
		if host.js == null or not bool(host.js.quiet): var p := AudioStreamPlayer3D.new(); p.stream = noise(what); p.volume_db = -16.0; p.max_distance = 12.0; n.add_child(p); p.play(); s.voice = p
	host.add_target(t)

func _process(dt: float) -> void:
	for s: Dictionary in taps:
		if s.left <= 0.0: continue
		s.left = maxf(s.left - dt, 0.0); if s.seen: s.seen.scale = Vector3(1.0 + 0.12 * sin(s.left * 41.0), 1.0, 1.0 - 0.12 * sin(s.left * 41.0))
		if s.left > 0.0: continue
		s.t.verb = s.off; if s.seen: s.seen.visible = false
		if s.voice: s.voice.queue_free(); s.voice = null

func _tap(r: Array) -> void:
	if _water == null: var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.82, 0.93, 0.98, 0.62); m.roughness = 0.1; _water = Shapes.even(m)
	var c := CylinderMesh.new(); c.top_radius = 0.0065; c.bottom_radius = 0.005; c.height = 0.17; c.radial_segments = 8; c.rings = 1; var w := MeshInstance3D.new(); w.mesh = c; w.material_override = _water; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; w.position = Vector3(0, 0.107, 0.168)
	_runs(Transform3D(Basis(Vector3.UP, r[4]).scaled(Vector3.ONE * float(r[5])), Vector3(r[1], r[2], r[3])), "water", 8.0, {"id": "tap:%s:%d" % [name, taps.size()], "at": Vector3(0, 0.15, 0.1), "reach": 1.7, "aim": 0.93, "title": "Tap", "text": ""}, "turn it off", "turn it on", w)
func _dryer(r: Array) -> void: _runs(Transform3D(Basis(Vector3.UP, r[4]), Vector3(r[1], r[2], r[3])), "air", 6.0, {"id": "dryer:%s:%d" % [name, taps.size()], "at": Vector3(0, -0.05, 0.1), "reach": 1.7, "aim": 0.9, "title": "Hand dryer", "text": ""}, "stop it", "dry your hands", null)
