extends Node3D
## The Stables: two rooms. In the first, horses appear above two holographic pads: those that wait for a verdict, painted, and models of
## the same card horse made by different AI models, in clay.
## In the second, every horse of the collection has a pedestal. One with a model stands on it, painted: on blue while it is in review, on
## gold once it is signed off, with the card it was made from beside it. The close look, the notes and the printable file are the page's: site/horses/view.js.
## Both rooms come from public/horses (docs/HORSES.md), so a new attempt or a finished horse never needs a change here.
## A horse is fetched only when it is picked, or when a visitor comes near its pedestal.

const Build := preload("res://kit/build.gd")
const M := "res://horses/models/"
const HALF := 7.4                    # half the width of both rooms
const HIGH := 3.9
const WALL := 0.2                    # the front wall, with the two ways in
const DOORS: Array[float] = [-4.0, 4.0]
const DOOR := Vector2(2.12, 2.74)      # a little less than the shopfront's own way in, so one can't look past its end
const SPLIT := -10.0                 # where the first room ends
const BACK := -10.4                  # and the second begins
const END := -34.4
const PADS := Vector2(3.0, -5.9)     # x (left and right) and z of the holopads
const FLOAT := 0.40                  # a horse's own base hovers this high
const SIZE := [1.35, 1.85, 2.35]     # how long a horse is above the pad, in metres
const COLS: Array[float] = [-2.0, 2.0, -3.95, 3.95, -5.9, 5.9]
const ROW := Vector2(-13.4, 2.05)    # the first row of pedestals, and how far apart they are
const TOP := 0.95                    # height of a pedestal
const LONG := 0.74                   # length of a horse on a pedestal
const NEAR := 8.0
const FAR := 13.0
const CARD := Vector2(0.30, 0.48)     # the picture on its little stand beside a pedestal
const CARD_AT := Vector3(0.6, 1.24, 0.2)
const KEEP := 12                      # how many models stay in memory after they were shown
const TINT := {"main": "2b4c3d", "accent": "c99a4b", "walnut": "4a2f1e", "cream": "e9dfcb", "brass": "d9a441", "dark": "17131f", "metal": "8a8f98", "glow_a": "ffd9a0", "glow_b": "8fe9ff", "leather": "7a3f22", "straw": "d8b45a"}

class Pad:
	var node: Node3D; var spin: Node3D; var shape: MeshInstance3D; var mat: ShaderMaterial; var paint: ShaderMaterial; var shown := {}; var want := ""; var size := 0; var scale_now := 1.35; var turning := true; var board: Node3D; var wait: Label3D; var target := {}; var part := 0.0; var beam: MeshInstance3D
class Stand:
	var horse := {}; var node: Node3D; var body: MeshInstance3D; var state := 0      # 0 nothing, 1 on its way, 2 there
	var paint: ShaderMaterial; var target := {}; var card: Array[MeshInstance3D] = []; var card_state := 0

var host: Node3D
var data := {}
var pads: Array[Pad] = []
var stands: Array[Stand] = []
var pairs: Array[Dictionary] = []
var waiting: Array = []              # the horses in review, the newest first
var asking := 0                      # which pad the open list is for
var meshes := {}                     # address -> mesh
var used: Array[String] = []         # the same addresses, the latest last
var loading := 0
var queue: Array[Dictionary] = []
var begun := false
var curtains: Array[MeshInstance3D] = []
var here_now := false
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func inside(p: Vector3) -> bool: return absf(p.x) < HALF and p.z < 0.2 and p.z > END and p.y > -1.0 and p.y < HIGH + 0.2
func mood() -> Dictionary: return {"sky": Color.html("1c2a24"), "ambient": Color.html("ffe9cc"), "energy": 0.62, "sun": 0.55, "fill": 0.32, "fog": Color.html("1c2a24"), "fog_density": 0.004}

func _put(n: String, p: Vector3, turn := 0.0, on: Node3D = self) -> Node3D: var m := Build.piece(M + n + ".glb", TINT, Vector3(0.4, 0.4, 0.4)); m.position = p; m.rotation.y = turn; on.add_child(m); return m
func _on(m: Node3D, spot: String, l: Node3D, out := 0.006) -> void:
	var at := m.find_child(spot, true, false) as Node3D; if at == null: return
	l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, 0, out)); m.add_child(l)

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Stables"; waiting = d.get("horses", []).filter(func(x: Dictionary) -> bool: return x.get("status", "") == "review"); waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.turn > b.turn); set_meta("joins", Vector3(40, 40, 20))
	_shell(); _ring(); _herd(); _pairs(); _desk()

# ---------------------------------------------------------------- walls, floor, roof

func _tiles(from: Vector3, to: Vector3, n: int, thick := 1.0) -> void:      # wall sections side by side; whoever walks along them has the wall on the left
	var along := (to - from) / n; var w := along.length(); var turn := atan2(-along.z, along.x)
	for i in n: var t := _put("wall_stable", from + along * (i + 0.5), turn); t.scale = Vector3(w / 2.0, (HIGH + 0.02) / HIGH, thick); t.position.y = -0.01      # a little into the floor and the ceiling, so that nothing lies in one plane with them

func _floor(z0: float, z1: float) -> void:
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(HALF * 2.0, z0 - z1); m.mesh = pm; m.position = Vector3(0, 0, (z0 + z1) * 0.5); var mat := ShaderMaterial.new(); mat.shader = preload("res://horses/shaders/planks.gdshader"); m.material_override = mat; add_child(m)

func _shell() -> void:
	var tint := {"main": TINT.main}
	# the front wall around the two ways in: solid boxes, with wall sections on the side of the room
	var x := -HALF
	for d: float in DOORS + [INF]:
		var to: float = minf(d - DOOR.x * 0.5, HALF); add_child(Build.box(Vector3((x + to) * 0.5, HIGH * 0.5, -WALL * 0.5), Vector3(to - x, HIGH, WALL), "main", tint)); Build.solid(self, Vector3((x + to) * 0.5, HIGH * 0.5, -WALL * 0.5 - 0.06), Vector3(to - x, HIGH, WALL + 0.12)); _tiles(Vector3(to, 0, -WALL), Vector3(x, 0, -WALL), 1 if to - x < 3.0 else 3)
		if d < INF:
			add_child(Build.box(Vector3(d, (HIGH + DOOR.y) * 0.5, -WALL * 0.5), Vector3(DOOR.x, HIGH - DOOR.y, WALL), "main", tint)); Build.solid(self, Vector3(d, (HIGH + DOOR.y) * 0.5, -WALL * 0.5), Vector3(DOOR.x, HIGH - DOOR.y, WALL)); add_child(Build.box(Vector3(d, DOOR.y + 0.07, -WALL - 0.03), Vector3(DOOR.x, 0.14, 0.06), "walnut", TINT)); add_child(Build.box(Vector3(d, HIGH - 0.06, -WALL - 0.035), Vector3(DOOR.x, 0.12, 0.07), "walnut", TINT))
			# From deep in the second room the mall outside is only a speck, and a flickering one: a curtain hangs there then.
			var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = DOOR + Vector2(0.02, 0.02); q.mesh = m; q.position = Vector3(d, DOOR.y * 0.5, -WALL * 0.5); q.rotation.y = PI; q.material_override = Build.mat("glow_far", {"glow_far": "16241d"}); q.visible = false; add_child(q); curtains.append(q)
		x = d + DOOR.x * 0.5
	for s: float in [-1.0, 1.0]:
		for r: Array in [[-WALL + 0.05, SPLIT - 0.05, 5], [BACK + 0.05, END - 0.01, 12]]: _tiles(Vector3(s * HALF, 0, r[1] if s > 0 else r[0]), Vector3(s * HALF, 0, r[0] if s > 0 else r[1]), r[2])
		Build.solid(self, Vector3(s * (HALF + 0.1), HIGH * 0.5, END * 0.5), Vector3(0.5, HIGH, -END))
		# beside the archway
		add_child(Build.box(Vector3(s * (5.3 + HALF) * 0.5, HIGH * 0.5, (SPLIT + BACK) * 0.5), Vector3(HALF - 5.3, HIGH, SPLIT - BACK - 0.04), "main", tint)); Build.solid(self, Vector3(s * (2.6 + HALF) * 0.5, HIGH * 0.5, (SPLIT + BACK) * 0.5), Vector3(HALF - 2.6, HIGH, SPLIT - BACK + 0.24))
		_tiles(Vector3(minf(s * 5.3, s * HALF), 0, SPLIT), Vector3(maxf(s * 5.3, s * HALF), 0, SPLIT), 1); _tiles(Vector3(maxf(s * 5.3, s * HALF), 0, BACK), Vector3(minf(s * 5.3, s * HALF), 0, BACK), 1)
	var arch := _put("archway", Vector3(0, 0, (SPLIT + BACK) * 0.5)); _on(arch, "sign", Build.label("The Collection", plain, 3.2, 0.24, Color.html("ffe2a8"), 1.1)); _on(arch, "sign_back", Build.label("The Holopads", plain, 3.2, 0.24, Color.html("ffe2a8"), 1.1)); Build.solid(self, Vector3(0, 3.45, (SPLIT + BACK) * 0.5), Vector3(5.2, 0.9, 0.4))
	# seen from as far away as the mall outside, so its planks and posts stand out twice as much
	_tiles(Vector3(-HALF, 0, END), Vector3(HALF, 0, END), 7, 2.2); Build.solid(self, Vector3(0, HIGH * 0.5, END + 0.08), Vector3(HALF * 2.0 + 1.0, HIGH, 0.5))
	_floor(0.0, (SPLIT + BACK) * 0.5); _floor((SPLIT + BACK) * 0.5, END); Build.solid(self, Vector3(0, -0.25, END * 0.5), Vector3(HALF * 2.0 + 1.0, 0.5, -END + 0.4)); Build.solid(self, Vector3(0, HIGH + 0.1, END * 0.5), Vector3(HALF * 2.0 + 1.0, 0.2, -END))
	var c := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(HALF * 2.0, -END); c.mesh = pm; c.position = Vector3(0, HIGH, END * 0.5); c.rotation.x = PI; c.material_override = Build.mat("ceil", {"ceil": "8f7f63"}); add_child(c)
	for z: float in [-WALL - 3.92, -WALL - 7.84, BACK - 4.0, BACK - 8.0, BACK - 12.0, BACK - 16.0, BACK - 20.0]: _put("truss", Vector3(0, HIGH, z))
	for x_: float in [-3.95, 0.0, 3.95]:
		for z: float in [BACK - 2.0, BACK - 6.0, BACK - 10.0, BACK - 14.0, BACK - 18.0, BACK - 22.0]: _put("ceiling_lamp", Vector3(x_, HIGH, z))
	for l: Vector2 in [Vector2(-5.4, -2.1), Vector2(0, -2.1), Vector2(5.4, -2.1), Vector2(-5.4, -9.1), Vector2(5.4, -9.1)]: _put("lantern", Vector3(l.x, HIGH, l.y))
	for l: Array in [[Vector3(0, 2.9, -2.2), "ffd9a0", 1.1, 7.0], [Vector3(-PADS.x, 2.7, PADS.y + 1.4), "d9f4ff", 0.75, 5.5], [Vector3(PADS.x, 2.7, PADS.y + 1.4), "d9f4ff", 0.75, 5.5], [Vector3(0, 2.9, -14.0), "ffd9a0", 1.4, 9.0], [Vector3(0, 2.9, -22.0), "ffd9a0", 1.4, 9.0], [Vector3(0, 2.9, -30.0), "ffd9a0", 1.4, 9.0]]:
		var o := OmniLight3D.new(); o.position = l[0]; o.light_color = Color.html(l[1]); o.light_energy = l[2]; o.omni_range = l[3]; o.light_specular = 0.2; add_child(o)

# ---------------------------------------------------------------- the holopads

func _ring() -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0; var p := Pad.new(); pads.append(p); var at := Vector3(s * PADS.x, 0, PADS.y)
		p.node = _put("holopad", at); Build.post(self, at, 1.12, 2.6); Build.shade(self, at, Vector2(2.5, 2.5), 0.5); _put("projector", Vector3(at.x, HIGH, at.z))
		p.beam = MeshInstance3D.new(); var cone := CylinderMesh.new(); cone.top_radius = 0.66; cone.bottom_radius = 0.76; cone.height = HIGH - 0.56 - 0.25; cone.cap_top = false; cone.cap_bottom = false; cone.radial_segments = 40; cone.rings = 1; p.beam.mesh = cone; p.beam.position.y = 0.25 + cone.height * 0.5; var bm := ShaderMaterial.new(); bm.shader = preload("res://horses/shaders/beam.gdshader"); p.beam.material_override = bm; p.node.add_child(p.beam)
		p.spin = Node3D.new(); Build.moves(p.spin); p.spin.position.y = FLOAT; p.node.add_child(p.spin); p.shape = MeshInstance3D.new(); p.mat = ShaderMaterial.new(); p.mat.shader = preload("res://horses/shaders/hologram.gdshader"); p.shape.material_override = p.mat; p.paint = ShaderMaterial.new(); p.paint.shader = preload("res://horses/shaders/horse.gdshader"); p.spin.add_child(p.shape)
		p.wait = Build.label("Pick a horse", plain, 1.1, 0.16, Color.html("8fe9ff"), 1.2); p.wait.position.y = 1.3; p.wait.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; p.node.add_child(p.wait)
		p.target = {"id": "pad:%d" % i, "node": p.node, "at": Vector3(0, 1.1, 0), "reach": 4.6, "title": "Holopad", "text": "Pick a horse at the stand in front of it.", "verb": "", "act": _bigger.bind(p)}; host.add_target(p.target)
		var c := _put("console", at + Vector3(0, 0, 2.05)); Build.solid(self, c.position + Vector3(0, 0.55, 0), Vector3(0.72, 1.1, 0.42)); Build.shade(self, c.position, Vector2(0.7, 0.6), 0.5); _on(c, "face", Build.label("PICK A HORSE", plain, 0.5, 0.1, Color.html("8fe9ff"), 1.2))
		host.add_target({"id": "pick:%d" % i, "node": c, "at": Vector3(0, 1.32, 0.1), "reach": 2.4, "title": "Pick a horse", "text": "Which one appears above this pad?", "verb": "choose", "act": _choose.bind(i)})
		p.board = _put("board", Vector3(s * (HALF - 0.42), 0, PADS.y - 0.1), -s * PI / 2); Build.solid(self, p.board.position + Vector3(0, 1.07, 0), Vector3(0.46, 2.14, 1.72)); Build.shade(self, p.board.position, Vector2(0.7, 1.9), 0.45)
	var c := _put("console", Vector3(0, 0, PADS.y + 2.6)); Build.solid(self, c.position + Vector3(0, 0.55, 0), Vector3(0.72, 1.1, 0.42)); Build.shade(self, c.position, Vector2(0.7, 0.6), 0.5); _on(c, "face", Build.label("SIDE BY SIDE", plain, 0.5, 0.1, Color.html("ffd9a0"), 1.2))
	host.add_target({"id": "pairs", "node": c, "at": Vector3(0, 1.32, 0.1), "reach": 2.4, "title": "Side by side", "text": "Two models of the same horse, or a first draft and what it became.", "verb": "choose a pair", "act": func() -> void:
		if host.js: host.js.choose("Side by side", JSON.stringify(range(pairs.size()).map(func(k: int) -> Dictionary: return {"id": "pair|%d" % k, "title": pairs[k].title, "sub": pairs[k].sub, "group": pairs[k].group})))})
	for s: float in [-1.0, 1.0]:
		var b := _put("hay_bench", Vector3(s * 3.9, 0, SPLIT + 0.62)); host.add_seat(b, [Vector3(-0.45, 0.46, 0), Vector3(0.45, 0.46, 0)], {"title": "Hay bales"}); Build.solid(self, b.position + Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.6)); Build.shade(self, b.position, Vector2(2.1, 0.9), 0.4)
		var r := _put("saddle_rack", Vector3(s * 6.35, 0, -1.35), -s * 0.9); Build.solid(self, r.position + Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.72), Vector3(0, -s * 0.9, 0)); Build.shade(self, r.position, Vector2(1.0, 1.0), 0.4)

func _key(a: Dictionary, v: Dictionary) -> String: return "%s/%s" % [a.id, v.file]
func _find(key: String) -> Dictionary:
	for x: Dictionary in waiting: if x.model == key: return {"h": x, "key": key, "mine": true}
	for a: Dictionary in data.get("attempts", []): for x: Dictionary in a.horses: for v: Dictionary in x.versions: if _key(a, v) == key: return {"a": a, "h": x, "v": v, "key": key}
	return {}

func _who(a: Dictionary) -> String: return str(a.model) + (" (%s)" % str(a.level) if a.get("level") else "")

func _pairs() -> void:
	var by := {}; var order: Array[String] = []
	for a: Dictionary in data.get("attempts", []):
		for x: Dictionary in a.horses:
			var v: Dictionary = x.versions[-1]
			for w: Dictionary in x.versions: if w.get("final", false): v = w
			if not by.has(x.name): by[x.name] = []; order.append(x.name)
			by[x.name].append([a, x, v])
	for n in order:
		var l: Array = by[n]
		for i in l.size(): for k in range(i + 1, l.size()): pairs.append({"title": "%s and %s" % [_who(l[i][0]), _who(l[k][0])], "sub": "The last version of each", "group": n, "left": _key(l[i][0], l[i][2]), "right": _key(l[k][0], l[k][2])})
	for n in order: for e: Array in by[n]: if e[1].versions.size() > 1 and e[1].versions[0] != e[2]: pairs.append({"title": "%s: first and last" % _who(e[0]), "sub": "%s  >  %s" % [e[1].versions[0].label, e[2].label], "group": n + ", first and last", "left": _key(e[0], e[1].versions[0]), "right": _key(e[0], e[2])})

func _choose(i: int) -> void:
	if host.js == null: return
	asking = i; var list: Array = waiting.map(func(x: Dictionary) -> Dictionary: return {"id": "pad|" + str(x.model), "title": x.name, "sub": "Round %d. %s. %s" % [int(x.round), x.kind, x.coat], "group": "In review: what do you think?"})
	for a: Dictionary in data.get("attempts", []): for x: Dictionary in a.horses: for v: Dictionary in x.versions: list.append({"id": "pad|" + _key(a, v), "title": x.name, "sub": "%s. %s" % [v.label, _day(str(v.get("done", "")))], "group": _who(a)})
	host.js.choose("Which horse?", JSON.stringify(list))

func chosen(id: String) -> void:
	var p := id.split("|", true, 1); if p.size() < 2: return
	match p[0]:
		"pad": _show(pads[asking], p[1])
		"pair": var q: Dictionary = pairs[int(p[1])]; _show(pads[0], q.left); _show(pads[1], q.right)
		"horse":
			for s in stands:
				if str(s.horse.name) != p[1]: continue
				var at := s.node.global_transform * Vector3(0, 0.05, 1.5); host.blink(func() -> void: host.walker.place(at, s.node.global_rotation.y)); return

func _show(p: Pad, key: String) -> void:
	var f := _find(key); if f.is_empty() or p.want == key: return
	p.want = key; p.shown = f; p.shape.mesh = null; p.part = 0.0; p.wait.text = "One moment…"; p.wait.visible = true; _tell(p)
	var mine: bool = f.get("mine", false)
	_fetch(key if mine else "attempts/" + key.trim_suffix(".glb") + ".horse", func(m: Mesh) -> void:
		if p.want != key: return
		if m == null: p.wait.text = "It couldn't be fetched"; p.want = ""; return
		if mine: _paint(p.paint, m)
		p.shape.material_override = p.paint if mine else p.mat; p.wait.visible = false; p.shape.mesh = m; p.part = 0.0; p.spin.rotation.y = 0.0; p.mat.set_shader_parameter("high", m.get_aabb().end.y))

func _day(d: String) -> String:
	var p := d.split("-"); return "%s %d, %s" % [["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][clampi(int(p[1]), 1, 12) - 1], int(p[2]), p[0]] if p.size() == 3 else ""

func _text(t: String, size: float, width: float, c: String) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = 48; l.outline_size = 0; l.pixel_size = size / 48.0; l.width = width / l.pixel_size; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.double_sided = false; l.modulate = Color.html(c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; l.vertical_alignment = VERTICAL_ALIGNMENT_TOP; return l

## What the board beside a pad says, and the prompt at the pad itself.
func _tell(p: Pad) -> void:
	var f := p.shown; var old := p.board.find_child("words", false, false); if old: p.board.remove_child(old); old.queue_free()
	var n := Node3D.new(); n.name = "words"; Build.moves(n); _on(p.board, "face", n, 0.008); var head := Build.label(str(f.h.name), plain, 1.3, 0.17, Color.html("ffe2a8"), 1.1); head.position = Vector3(0, 0.56, 0); n.add_child(head)
	if f.get("mine", false): _tell_mine(p, n); return
	p.target.act = _bigger.bind(p)
	var by := Build.label(str(f.a.model), plain, 1.3, 0.115, Color.html("8fe9ff"), 1.1); by.position = Vector3(0, 0.38, 0); n.add_child(by)
	var y := 0.25
	for row: Array in [["Level", str(f.a.get("level", ""))], ["Version", str(f.v.label)], ["Finished", _day(str(f.v.get("done", "")))], ["Round", str(int(f.v.round)) if f.v.get("round") else ""], ["Verdict", str(f.h.get("verdict", "")).capitalize()]]:
		if row[1] == "": continue
		var k := _text(row[0], 0.074, 0.44, "c99a4b"); k.position = Vector3(-0.68, y, 0); n.add_child(k); var v := _text(row[1], 0.074, 0.94, "f3ead8"); v.position = Vector3(-0.24, y, 0); n.add_child(v); y -= 0.125 if str(row[1]).length() < 26 else 0.215
	var more := _text("I, at the pad: the job and all the details", 0.045, 1.36, "8fe9ff"); more.position = Vector3(-0.68, -0.6, 0); n.add_child(more)
	p.target.title = "%s by %s" % [f.h.name, _who(f.a)]; p.target.text = "%s.   Z, X  turn it   T  stop or go   R, F  size" % f.v.label if not (host.js and bool(host.js.touch)) else "%s." % f.v.label; p.target.verb = "see it bigger"; p.target["info"] = func() -> void: if host.js: host.js.info("horse:" + str(f.key))

## The same for a horse in review: the card it was made from, and E opens the close look, where the notes are.
func _tell_mine(p: Pad, n: Node3D) -> void:
	var x: Dictionary = p.shown.h; var y := 0.36
	if x.get("card"):
		var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(0.55, 0.88); q.mesh = m; q.position = Vector3(-0.38, 0.0, 0); q.visible = false; n.add_child(q)
		if host.js: Build.picture(q, _url(str(x.card)), func(t: Texture2D) -> void: q.material_override = _print(t); q.visible = true)
	var left := -0.04 if x.get("card") else -0.68
	for row: Array in [["Round %d, in review" % int(x.round), "8fe9ff"], [str(x.kind), "f3ead8"], [str(x.coat), "f3ead8"]]:
		var l := _text(row[0], 0.074, 0.68 - left, row[1]); l.position = Vector3(left, y, 0); n.add_child(l); y -= 0.13 * ceilf(str(row[0]).length() / (18.0 if x.get("card") else 34.0)) + 0.03
	var touch: bool = host.js and bool(host.js.touch); var more := _text("Look closely to turn it, zoom in and write a note" if touch else "E, at the pad: zoom in and write a note", 0.045, 1.36, "8fe9ff"); more.position = Vector3(-0.68, -0.6, 0); n.add_child(more)
	p.target.title = str(x.name); p.target.text = "Round %d, in review." % int(x.round) + ("" if touch else "   Z, X  turn it   T  stop or go   R, F  size"); p.target.verb = "look closely"; p.target.erase("info"); p.target.act = func() -> void: if host.js: host.js.horse(str(x.name))

func _bigger(p: Pad) -> void:
	if p.shown.is_empty(): return
	p.size = (p.size + 1) % SIZE.size(); p.target.verb = "see it smaller" if p.size == SIZE.size() - 1 else "see it bigger"

func pressed(key: int) -> void:
	var p := _nearest(); if p == null: return
	if key == KEY_T: p.turning = not p.turning
	elif key == KEY_R: p.size = mini(p.size + 1, SIZE.size() - 1)
	elif key == KEY_F: p.size = maxi(p.size - 1, 0)

func _nearest() -> Pad:
	var at := to_local(host.walker.global_position); var best: Pad = null; for p in pads: if p.node.position.distance_to(at) < 5.0 and not p.shown.is_empty() and (best == null or p.node.position.distance_to(at) < best.node.position.distance_to(at)): best = p
	return best

# ---------------------------------------------------------------- the collection

func _herd() -> void:
	var list: Array = data.get("horses", []).duplicate(); var centre: Variant = null
	for h: Dictionary in list: if h.name == data.get("centre", ""): centre = h
	if centre: list.erase(centre)
	var spots: Array[Vector3] = []; for i in list.size(): spots.append(Vector3(COLS[i % COLS.size()], 0, ROW.x - floorf(i / float(COLS.size())) * ROW.y))
	if centre: list.append(centre); spots.append(Vector3(0, 0, ROW.x - ceilf((list.size() - 1) / float(COLS.size())) * ROW.y - 0.3))
	var kinds := {"approved": [], "review": [], "": []}; var all: Array[Transform3D] = []; var count := {"approved": 0, "review": 0, "": 0}; var held: Array[Transform3D] = []
	for i in list.size():
		var s := Stand.new(); s.horse = list[i]; s.node = Node3D.new(); s.node.position = spots[i]; add_child(s.node); stands.append(s); var done: bool = s.horse.get("model") != null; var how := str(s.horse.get("status", "")); var t := Transform3D(Basis.IDENTITY, spots[i]); all.append(t); kinds[how].append(t); count[how] += 1
		Build.solid(self, spots[i] + Vector3(0, 0.8 if done else 0.475, 0), Vector3(0.8, 1.6 if done else 0.95, 0.64))
		for side: Array in [[0.0, 1.0], [PI, -1.0]]:
			var l := Build.label(str(s.horse.name), plain, 0.56, 0.088 if not done else 0.078, Color.html("ffe2a8" if done else "cdbf9f"), 1.1 if done else 1.0); l.position = Vector3(0, 0.72 if not done else 0.742, _plate_z * side[1]); l.rotation.y = side[0]; l.visibility_range_end = 11.0; s.node.add_child(l)
			if done: var r := Build.label("Round %d, %s" % [int(s.horse.round), "signed off" if how == "approved" else "in review"], plain, 0.5, 0.036, Color.html("fff3cf" if how == "approved" else "bcd9ff"), 1.1); r.position = Vector3(0, 0.677, _plate_z * side[1]); r.rotation.y = side[0]; r.visibility_range_end = 7.0; s.node.add_child(r)
		s.target = {"id": "stand:" + str(s.horse.name), "node": s.node, "at": Vector3(0, 1.05, 0), "reach": 2.3, "aim": 0.8, "title": str(s.horse.name), "text": _about(s), "verb": "look closely" if done else ""}
		if done: s.target["act"] = func() -> void: if host.js: host.js.horse(str(s.horse.name))
		host.add_target(s.target)
		if s.horse.get("card"): held.append(t)
	_many(_holder(), held)
	for how: String in kinds: _many(_pedestal(how), kinds[how])
	var sh := Node3D.new(); Build.shade(sh, Vector3.ZERO, Vector2(0.95, 0.8), 0.5); var one := sh.get_child(0) as MeshInstance3D; var m := one.mesh.duplicate() as Mesh; m.surface_set_material(0, one.material_override); _many(m, all.map(func(t: Transform3D) -> Transform3D: return t.translated(Vector3(0, 0.01, 0)))); sh.free()
	var c := _put("console", Vector3(0, 0, BACK - 1.7)); Build.solid(self, c.position + Vector3(0, 0.55, 0), Vector3(0.72, 1.1, 0.42)); Build.shade(self, c.position, Vector2(0.7, 0.6), 0.5); _on(c, "face", Build.label("FIND A HORSE", plain, 0.5, 0.1, Color.html("ffd9a0"), 1.2))
	host.add_target({"id": "find", "node": c, "at": Vector3(0, 1.32, 0.1), "reach": 2.4, "title": "The collection", "text": "%d horses. %d signed off, %d in review." % [list.size(), count.approved, count.review], "verb": "find a horse", "act": func() -> void:
		if host.js: host.js.choose("Find a horse", JSON.stringify([["review", "In review, on blue"], ["approved", "Signed off, on gold"], ["", "Not made yet"]].map(func(g: Array) -> Array: return stands.filter(func(s: Stand) -> bool: return str(s.horse.get("status", "")) == g[0]).map(_row.bind(g[1]))).reduce(func(a: Array, b: Array) -> Array: return a + b, [])))})

func _about(s: Stand) -> String:
	var text := "%s. %s." % [s.horse.kind, s.horse.coat]; if s.horse.get("model") == null: return text + "\nNot made yet."
	var mine := str(host.js.horseSays(str(s.horse.name))) if host.js and host.js.horseSays != null else ""; return text + "\n" + ("Round %d, signed off." if s.horse.status == "approved" else "Round %d, in review.") % int(s.horse.round) + (" " + mine if mine != "" else "")

## The same pedestal for all of them, in the colours of what became of the horse: shiny gold, blue, or dim while there is none.
func _pedestal(how: String) -> Mesh:
	var tint := TINT.duplicate()
	match how:
		"approved": tint.merge({"walnut": "e0a92e", "cream": "f3cd62", "brass": "fff0b0", "dark": "6d4a10", "glow_a": "fff0c0"}, true)
		"review": tint.merge({"walnut": "2459b3", "cream": "3f7fe0", "brass": "a9c9f5", "dark": "10264d", "glow_a": "9cc8ff"}, true)
		_: tint.merge({"glow_a": "6b5a40", "cream": "5f6a5c"}, true)
	var m := Build.mesh_of(M + "pedestal.glb", tint)
	if how == "approved":
		for i in m.get_surface_count():
			var s := m.surface_get_material(i) as StandardMaterial3D
			if s and s.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED: var g := s.duplicate() as StandardMaterial3D; g.metallic = 0.45; g.roughness = 0.2; g.metallic_specular = 1.0; g.emission_enabled = true; g.emission = g.albedo_color; g.emission_energy_multiplier = 0.16; m.surface_set_material(i, g)
	return m

## What holds a card beside a pedestal: a thin post and a board. The picture comes when someone is near.
func _holder() -> Mesh:
	var a := ArrayMesh.new()
	for part: Array in [[Vector3(0.022, CARD_AT.y - CARD.y * 0.5, 0.022), Vector3(CARD_AT.x, (CARD_AT.y - CARD.y * 0.5) * 0.5, CARD_AT.z), "brass"], [Vector3(0.2, 0.02, 0.2), Vector3(CARD_AT.x, 0.01, CARD_AT.z), "brass"], [Vector3(CARD.x + 0.03, CARD.y + 0.03, 0.016), CARD_AT, "walnut"]]:
		var b := BoxMesh.new(); b.size = part[0]; var st := SurfaceTool.new(); st.append_from(b, 0, Transform3D(Basis.IDENTITY, part[1])); st.set_material(Build.mat(part[2], TINT)); st.commit(a)
	return a

func _url(file: String) -> String: return host.js.absolute(str(data.get("base", "../horses/")) + file)
func _print(t: Texture2D) -> Material: var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_texture = t; m.albedo_color = Color(0.92, 0.9, 0.86); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; return m

## The card, on both sides of its board: the aisles are in front of a pedestal and behind it.
func _card(s: Stand) -> void:
	s.card_state = 1
	Build.picture(s.node, _url(str(s.horse.card)), func(t: Texture2D) -> void:
		var m := _print(t); s.card_state = 2
		for side: float in [0.0, 1.0]: var q := MeshInstance3D.new(); var k := QuadMesh.new(); k.size = CARD; q.mesh = k; q.material_override = m; q.position = CARD_AT + Vector3(0, 0, 0.011 - 0.022 * side); q.rotation.y = PI * side; Build.moves(q); s.node.add_child(q); s.card.append(q))

## Just inside: what someone wrote about the horses, to take along.
func _desk() -> void:
	var c := _put("console", Vector3(0, 0, -1.5), PI); Build.solid(self, c.position + Vector3(0, 0.55, 0), Vector3(0.72, 1.1, 0.42)); Build.shade(self, c.position, Vector2(0.7, 0.6), 0.5); _on(c, "face", Build.label("YOUR NOTES", plain, 0.5, 0.1, Color.html("ffd9a0"), 1.2))
	host.add_target({"id": "notes", "node": c, "at": Vector3(0, 1.32, 0.1), "reach": 2.4, "title": "Your notes", "text": "What you wrote about the horses, to download.", "verb": "see them", "act": func() -> void: if host.js: host.js.horseNotes()})

const _plate_z := 0.303
func _row(s: Stand, group: String) -> Dictionary: return {"id": "horse|" + str(s.horse.name), "title": str(s.horse.name), "sub": "%s. %s" % [s.horse.kind, s.horse.coat], "group": group}

func _many(mesh: Mesh, at: Array) -> void:
	if at.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = at.size(); for i in at.size(): mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.set_meta("at", func(i: int) -> Transform3D: return at[i]); add_child(n)

# ---------------------------------------------------------------- fetching

## One at a time: each takes a moment to put on the graphics card, and two in one frame would be felt. What was shown last stays in memory, the rest is let go.
func _fetch(key: String, then: Callable) -> void:
	if meshes.has(key): used.erase(key); used.append(key); then.call(meshes[key]); return
	queue.append({"key": key, "then": then}); _next()

func _next() -> void:
	while loading < 1 and not queue.is_empty():
		var q: Dictionary = queue.pop_front(); if meshes.has(q.key): q.then.call(meshes[q.key]); continue
		if host.js == null: q.then.call(null); continue
		loading += 1; var r := HTTPRequest.new(); r.accept_gzip = false; r.download_chunk_size = 1 << 23; add_child(r)      # the browser has unpacked it already
		var end := func(m: Mesh) -> void:
			r.queue_free(); loading -= 1
			if m: meshes[q.key] = m; used.append(q.key); if used.size() > KEEP: meshes.erase(used.pop_front())
			q.then.call(m); _next()
		r.request_completed.connect(func(_a: int, code: int, _h: PackedStringArray, bytes: PackedByteArray) -> void: end.call(shape_of(bytes) if code == 200 else null))
		if r.request(host.js.absolute(str(data.get("base", "../horses/")) + str(q.key))) != OK: end.call(null)

## Reads a .horse file, see tools/horse-file.mjs. Its numbers are already as the graphics card wants them.
static func shape_of(b: PackedByteArray) -> Mesh:
	if b.size() < 20 or b.slice(0, 4).get_string_from_ascii() != "HRS1": return null
	var n := b.decode_u32(4); var ni := b.decode_u32(8); var np := b.decode_u32(12); var paint := b.decode_u32(16) == 1; var at := 20; var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.slice(at, at + n * 12).to_vector3_array(); at += n * 12; a[Mesh.ARRAY_NORMAL] = b.slice(at, at + n * 12).to_vector3_array(); at += n * 12
	if paint: a[Mesh.ARRAY_TEX_UV] = b.slice(at, at + n * 8).to_vector2_array(); at += n * 8; a[Mesh.ARRAY_COLOR] = b.slice(at, at + n * 16).to_color_array(); at += n * 16
	a[Mesh.ARRAY_INDEX] = b.slice(at, at + ni * 4).to_int32_array(); at += ni * 4; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if np > 0: var img := Image.new(); if img.load_png_from_buffer(b.slice(at, at + np)) == OK: img.generate_mipmaps(); m.set_meta("picture", ImageTexture.create_from_image(img))
	m.set_meta("paint", paint); return m

func _paint(on: ShaderMaterial, m: Mesh) -> void: on.set_shader_parameter("paint", 1.0 if m.has_meta("paint") and m.get_meta("paint") else 0.0); on.set_shader_parameter("picture", m.get_meta("picture") if m.has_meta("picture") else null)

func place(s: Stand, m: Mesh) -> void:
	if s.body == null: s.body = MeshInstance3D.new(); s.body.position.y = TOP + 0.002; s.body.scale = Vector3.ONE * LONG; s.paint = ShaderMaterial.new(); s.paint.shader = preload("res://horses/shaders/horse.gdshader"); s.body.material_override = s.paint; s.node.add_child(s.body)
	_paint(s.paint, m)
	s.body.mesh = m; s.state = 2

# ---------------------------------------------------------------- while walking

func watch(p: Vector3, is_here: bool) -> void:
	visible = p.z < 8.0 and absf(p.x) < 16.0 and absf(p.y) < 3.0; here_now = is_here
	if not visible: return
	for c in curtains: c.visible = p.z < BACK - 3.0
	if is_here and not begun:
		begun = true
		if waiting.size() > 1: _show(pads[0], waiting[0].model); _show(pads[1], waiting[1].model)
		elif not pairs.is_empty(): _show(pads[0], pairs[0].left); _show(pads[1], pairs[0].right)
	var next: Stand = null; var near := NEAR
	for s in stands:
		var d := s.node.position.distance_to(p)
		if s.horse.get("card") and host.js:
			if s.card_state == 0 and d < NEAR and is_here: _card(s)
			elif s.card_state == 2 and d > FAR: s.card_state = 0; s.card.map(func(q: Node) -> void: q.queue_free()); s.card.clear()
		if s.horse.get("model") == null: continue
		if d < 3.0 and is_here: s.target.text = _about(s)
		if s.state == 0 and d < near and is_here: next = s; near = d
		elif s.state == 2 and d > FAR: s.state = 0; s.body.mesh = null
	if next and loading == 0 and queue.is_empty(): next.state = 1; _fetch(str(next.horse.model), func(m: Mesh) -> void: if m: place(next, m) else: next.state = 0)      # the nearest first

func _process(dt: float) -> void:
	if not visible: return
	var mine: Pad = _nearest() if here_now and host.can_move() else null
	for p in pads:
		var by := float(Input.is_physical_key_pressed(KEY_X)) - float(Input.is_physical_key_pressed(KEY_Z)) if p == mine else 0.0
		if by != 0.0: p.turning = false; p.spin.rotation.y += by * dt * 1.6
		elif p.turning: p.spin.rotation.y += dt * 0.35
		p.scale_now = lerpf(p.scale_now, SIZE[p.size], 1.0 - exp(-dt * 6.0)); p.shape.scale = Vector3.ONE * p.scale_now
		if p.shape.mesh and p.part < 1.2: p.part += dt * 0.9; p.mat.set_shader_parameter("part", p.part)
