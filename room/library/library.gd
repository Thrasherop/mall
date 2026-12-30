extends Node3D
## The public library: a reading room behind the mall's bookshop front. Its books come from public/library.json.
## You can take one from a shelf, or ask at the desk and have it sent up the tube.

const Build := preload("res://kit/build.gd")
const M := "res://library/models/"
const HALF := 4.5
const BAY := 4.0
const SHELF_Y: Array[float] = [2.60, 2.14, 1.68, 1.22, 0.76, 0.30]     # as built into the bookcase
const TINT := {"walnut": "4d3123", "glow_a": "ffd39a", "glow_b": "4a68a8", "glow_c": "ffd27a", "green": "1f6b4a", "main": "7d2f2f", "accent": "2f5a45", "dark": "241712", "plum": "2a1a14"}
const COVERS: Array[String] = ["7d2f2f", "2f5a45", "2d4675", "8a5a1f", "5b2f5e", "23606b", "93472c", "4a4f2a", "6b2540", "38435c"]
const PAGE := Vector2(0.27, 0.37)

var host: Node3D
var data := {}
var books := {}                      # id -> its line in the list
var bays := 4
var tube: Node3D
var capsule: Node3D
var drop := Vector3(0, 1.05, 0.3)
var sent: Node3D                     # the book lying in the tube's bay
var hiss: AudioStreamWAV
var serif: Font = preload("res://library/fonts/CinzelDecorative-Bold.ttf")
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func inside(p: Vector3) -> bool: return absf(p.x) < HALF and p.z < 0.2 and p.z > -BAY * bays - 0.2 and p.y > -1.0 and p.y < 5.2
func mood() -> Dictionary: return {"sky": Color.html("1b2440"), "ambient": Color.html("fff0df"), "energy": 0.72, "sun": 0.42, "fill": 0.2}
func watch(p: Vector3, _here: bool) -> void: visible = p.z < 9.0 and absf(p.x) < 14.0

func _put(n: String, p: Vector3, turn := 0.0, tint := TINT, on: Node3D = self) -> Node3D: var m := Build.piece(M + n + ".glb", tint, Vector3(0.3, 0.3, 0.3)); m.position = p; m.rotation.y = turn; on.add_child(m); return m
func _sign(on: Node3D, spot: String, t: String, f: Font, w: float, h: float, c: String, back := Vector3(0, 1, 0.1)) -> void:
	var at := on.find_child(spot, true, false) as Node3D; var l := Build.label(t, f, w, h, Color.html(c), 1.1); l.transform = at.transform.orthonormalized() if at else Transform3D(Basis.IDENTITY, back); l.translate_object_local(Vector3(0, 0, 0.012)); on.add_child(l)

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Library"; set_meta("joins", Vector3(40, 40, 40)); var shelves: Array[String] = []; var on := {}
	for b: Dictionary in d.get("books", []): books[b.id] = b; if not on.has(b.shelf): on[b.shelf] = []; shelves.append(b.shelf)
	for b: Dictionary in d.get("books", []): on[b.shelf].append(b)
	bays = maxi(4, 1 + ceili(shelves.size() / 2.0)); var end := -BAY * bays
	for i in bays:
		var z := -BAY * (i + 0.5); _put("wall_bay", Vector3(0, 0, z)); _put("wall_bay", Vector3(0, 0, z), PI); _put("ceiling_bay", Vector3(0, 0, z))
		if i == 1: _put("chandelier", Vector3(0, 4.9, z))
	for s: float in [-1.0, 1.0]: Build.solid(self, Vector3(s * (HALF - 0.075), 2.6, end * 0.5), Vector3(0.25, 5.4, -end)); Build.solid(self, Vector3(s * 2.85, 2.6, -0.06), Vector3(3.3, 5.4, 0.3)); add_child(Build.box(Vector3(s * 2.8, 2.6, -0.06), Vector3(3.4, 5.2, 0.12), "walnut", TINT)); add_child(Build.box(Vector3(s * 1.155, 1.42, -0.13), Vector3(0.13, 2.84, 0.06), "brass", TINT))
	add_child(Build.box(Vector3(0, 4.02, -0.06), Vector3(2.4, 2.36, 0.12), "walnut", TINT)); add_child(Build.box(Vector3(0, 2.88, -0.13), Vector3(2.44, 0.1, 0.06), "brass", TINT)); Build.solid(self, Vector3(0, 4.05, -0.06), Vector3(2.4, 2.4, 0.3))
	Build.solid(self, Vector3(0, -0.25, end * 0.5), Vector3(HALF * 2 + 1, 0.5, -end + 0.5)); Build.solid(self, Vector3(0, 5.3, end * 0.5), Vector3(HALF * 2 + 0.1, 0.3, -end));      # no wider than what one sees: the arcade's upper floor is right behind these walls
	Build.solid(self, Vector3(0, 2.6, end - 0.1), Vector3(HALF * 2, 5.4, 0.5))
	_floor(end); _members(end); _desk()
	var k := 0
	for i in range(1, bays):
		for s: float in [-1.0, 1.0]: _case(Vector3(s * (HALF - 0.02), 0, -BAY * (i + 0.5)), -s * PI / 2, shelves[k] if k < shelves.size() else "", on.get(shelves[k], []) if k < shelves.size() else [], k); k += 1
	_lamp(_put("reading_table", Vector3(0, 0, -BAY * 1.9), PI / 2), Vector3(0, 1.0, 0), 0.9, 2.6); Build.solid(self, Vector3(0, 0.45, -BAY * 1.9), Vector3(1.1, 0.9, 2.4)); Build.shade(self, Vector3(0, 0, -BAY * 1.9), Vector2(1.3, 2.6))
	for s: float in [-1.0, 1.0]: host.add_seat(_put("armchair", Vector3(s * 1.25, 0, -BAY * 3.1), PI - s * 0.5), [Vector3(0, 0.47, 0)], {"title": "Armchair"}); Build.solid(self, Vector3(s * 1.25, 0.5, -BAY * 3.1), Vector3(0.8, 1.0, 0.8), Vector3(0, -s * 0.5, 0)); Build.shade(self, Vector3(s * 1.25, 0, -BAY * 3.1), Vector2(1, 1))
	_globe(_put("globe", Vector3(-3.3, 0, -1.7), 0.6)); Build.post(self, Vector3(-3.3, 0, -1.7), 0.4, 1.0); Build.shade(self, Vector3(-3.3, 0, -1.7), Vector2(0.8, 0.8)); _put("ladder", Vector3(-HALF + 1.05, 0, -BAY * 2.0), PI / 2); Build.solid(self, Vector3(-HALF + 0.9, 1.0, -BAY * 2.0), Vector3(1.0, 2.0, 0.54))
	for z: float in [-2.0, -7.0, -12.5]: var o := OmniLight3D.new(); o.position = Vector3(0, 3.4, z); o.omni_range = 7.5; o.light_energy = 1.0; o.light_color = Color.html("ffcf96"); add_child(o)

func _floor(end: float) -> void:
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(HALF * 2, -end); m.mesh = pm; m.position = Vector3(0, 0, end * 0.5); var mat := ShaderMaterial.new(); mat.shader = preload("res://library/shaders/parquet.gdshader"); mat.set_shader_parameter("rug", Vector4(-1.6, end + 1.4, 1.6, -4.6)); mat.set_shader_parameter("half_width", HALF); mat.set_shader_parameter("z_mid", end * 0.5); m.material_override = mat; add_child(m)

## The way on to the sign-in library, at the far end.
func _members(end: float) -> void:
	var w := _put("end_door", Vector3(0, 0, end)); Build.solid(self, Vector3(0, 1.5, end), Vector3(2.6, 3.0, 0.48)); Build.post(self, Vector3(-2.02, 0, end + 0.39), 0.2, 1.9); Build.post(self, Vector3(2.04, 0, end + 0.37), 0.18, 0.95); var m: Dictionary = data.get("members", {}); _sign(w, "sign", str(m.get("name", "Members")), plain, 1.6, 0.2, "f6ead7", Vector3(0, 3.6, 0.1))
	_umbrella(Vector3(1.94, 0.8, end + 0.34), -0.07, "0f7f86"); _umbrella(Vector3(2.14, 0.8, end + 0.41), 0.07, "6b2f5e")
	var open: bool = str(m.get("url", "")) != "" and not m.get("soon", true)
	host.add_target({"id": "members:library", "node": w, "at": Vector3(0, 1.6, 0.3), "reach": 3.4, "title": str(m.get("name", "Members")), "text": str(m.get("about", "")) + ("\nThis leaves the mall and opens %s, where you sign in." % m.host if open else "\nOpening soon."), "verb": "sign in" if open else "", "act": func() -> void: if open and host.js: host.js.go("library")})

# ---------------------------------------------------------------- things to use

var ball: Node3D
var spin := 0.0

func _globe(g: Node3D) -> void:
	ball = Build.moves(g.find_child("ball", true, false)); if ball == null: return
	host.add_target({"id": "globe", "node": g, "at": Vector3(0, 0.75, 0), "reach": 2.3, "aim": 0.85, "title": "Globe", "text": "", "verb": "spin it", "act": func() -> void: spin = minf(spin + 5.0, 14.0); host.sound("swish", g, -16.0)})

func _process(dt: float) -> void: if ball and spin > 0.01: spin *= exp(-dt * 0.6); ball.rotate_object_local(Vector3.UP, spin * dt)

## A lamp with a switch: its glass shines or not, and with it a small light of its own.
func _lamp(m: Node3D, at: Vector3, aim: float, reach: float) -> void:
	Build.moves(m)
	var o := OmniLight3D.new(); o.position = at + Vector3(0, 0.1, 0); o.omni_range = 2.6; o.light_energy = 0.7; o.light_color = Color.html("ffcf96"); m.add_child(o)
	host.add_target({"id": "lamp:%d" % roundi(-m.position.z * 10), "node": m, "at": at, "reach": reach, "aim": aim, "title": "Lamp", "text": "", "verb": "switch it off", "act": func() -> void: o.visible = not o.visible; Build.relight(m, "glow_a", o.visible, TINT); host.sound("clunk", m, -18.0); _say(m, "switch it off" if o.visible else "switch it on")})
func _say(m: Node3D, verb: String) -> void: for t: Dictionary in host.targets: if t.node == m and str(t.id).begins_with("lamp"): t.verb = verb

## The umbrellas in the stand by the members' door. They may leave the library.
func _umbrella(p: Vector3, lean: float, tint: String) -> void:
	var u := _put("umbrella", p, 0.0, {"main": tint, "walnut": "4d3123"}); Build.moves(u); u.rotation = Vector3(0.05, lean * 3.0, PI + lean); var roof := u.find_child("canopy", true, false) as Node3D; var roll := u.find_child("furled", true, false) as Node3D; if roof == null: return
	roof.visible = false; var shut := Transform3D(Basis.from_euler(Vector3(-0.35, 0.2, -0.25)), Vector3(0.2, -0.3, -0.5)); var over := Transform3D(Basis.from_euler(Vector3(-0.06, 0, -0.05)), Vector3(0.17, -0.13, -0.27)); var thing := {"id": "umbrella", "kind": "umbrella", "node": u, "title": "Umbrella", "verb": "open it", "size": 0.42, "pose": shut}
	var turn := func(open: bool) -> void:
		roof.visible = open; roll.visible = not open; roof.scale = Vector3(0.2, 1.6, 0.2) if open else Vector3.ONE; host.sound("puff", u); if open: create_tween().tween_property(roof, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	thing["act"] = func() -> void: var open := not roof.visible; turn.call(open); host.held.verb = "close it" if open else "open it"; create_tween().tween_property(u, "transform", over.scaled_local(Vector3.ONE * 0.56) if open else shut.scaled_local(Vector3.ONE * 0.42), 0.25); host.say()
	thing["fold"] = func() -> void: if roof.visible: turn.call(false)
	thing["grip"] = Vector3(0, 0, 0)
	host.add_target({"id": "umbrella", "node": u, "at": Vector3(0, 0.05, 0), "reach": 2.4, "aim": 0.9, "title": "Umbrella", "text": "", "verb": "take it", "empty_hand": true, "act": func() -> void: thing.verb = "open it"; host.take(thing.duplicate())})

# ---------------------------------------------------------------- shelves

func _case(p: Vector3, turn: float, title: String, list: Array, n: int) -> void:
	var c := Node3D.new(); c.position = p; c.rotation.y = turn; add_child(c); var m := _put("bookcase", Vector3.ZERO, 0.0, TINT, c); Build.solid(c, Vector3(0, 1.7, 0.22), Vector3(3.5, 3.4, 0.5))
	if title != "": _sign(m, "sign", title, serif, 2.0, 0.17, "e8c27a", Vector3(0, 3.24, 0.44))
	var back := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(3.1, 2.9); back.mesh = q; back.position = Vector3(0, 1.6, 0.052); back.material_override = Build.mat("dark", TINT); c.add_child(back)
	# The library's own books stand face-out at eye level; the rest of the shelves are filled with others that are only for show.
	var rows: Array = [3, 2]; var per := 6
	for i in list.size(): var r: int = i / per; var in_row := mini(per, list.size() - r * per); _book(c, list[i], Vector3((i % per - (in_row - 1) * 0.5) * 0.5, SHELF_Y[rows[r]], 0.27), n * 3 + i)
	var used := ceili(list.size() / float(per)); var rng := RandomNumberGenerator.new(); rng.seed = 77 + n; var spots: Array = []
	for r in SHELF_Y.size():
		if r in rows.slice(0, used): continue
		var x := -1.5
		while x < 1.46:
			if rng.randf() < 0.05: x += rng.randf_range(0.08, 0.3); continue
			var w := rng.randf_range(0.8, 1.45); spots.append([Vector3(x + 0.0375 * w, SHELF_Y[r], 0.07), Vector3(w, rng.randf_range(0.82, 1.02), rng.randf_range(0.85, 1.0)), Color.html(COVERS[rng.randi() % COVERS.size()]).darkened(rng.randf_range(0.0, 0.35))]); x += 0.075 * w + 0.003
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _filler(); mm.instance_count = spots.size()
	for i in spots.size(): mm.set_instance_transform(i, Transform3D(Basis.from_scale(spots[i][1]), spots[i][0])); mm.set_instance_color(i, spots[i][2])
	var node := MultiMeshInstance3D.new(); node.multimesh = mm; node.set_meta("at", func(i: int) -> Transform3D: return Transform3D(Basis.from_scale(spots[i][1]), spots[i][0])); c.add_child(node)

static var _fill: Mesh
func _filler() -> Mesh:
	if _fill: return _fill
	_fill = Build.mesh_of(M + "book.glb", TINT)
	for i in _fill.get_surface_count():
		var s := _fill.surface_get_material(i) as StandardMaterial3D
		if s and s == Build.mat("main", TINT): var t := s.duplicate() as StandardMaterial3D; t.vertex_color_use_as_albedo = true; t.albedo_color = Color.WHITE; _fill.surface_set_material(i, t)
	return _fill

func _cover(b: Dictionary, n: int, on: Node3D) -> MeshInstance3D:
	var tint := {"main": COVERS[hash(str(b.id)) % COVERS.size()], "accent": "e8c27a", "cream": "f3e6cd"}
	on.add_child(Build.box(Vector3(0, PAGE.y * 0.5, -0.022), Vector3(PAGE.x, PAGE.y, 0.044), "main", tint)); on.add_child(Build.box(Vector3(0.004, PAGE.y * 0.5, -0.022), Vector3(PAGE.x - 0.004, PAGE.y - 0.014, 0.036), "cream", tint))
	var face := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = PAGE; face.mesh = q; face.position = Vector3(0, PAGE.y * 0.5, 0.001); face.material_override = Build.mat("main", tint); on.add_child(face)
	for y: float in [PAGE.y - 0.022, 0.022]: on.add_child(Build.box(Vector3(0, y, 0.002), Vector3(PAGE.x - 0.03, 0.004, 0.002), "accent", tint))
	var words := str(b.title).get_slice(":", 0).get_slice(";", 0).get_slice(" (", 0); var t := _lines(words, 14); var l := Build.label(t, plain, PAGE.x - 0.05, 0.036 * (t.count("\n") + 1), Color.html("fbe9c0")); l.position = Vector3(0, PAGE.y * 0.62, 0.004); on.add_child(l)
	var a := Build.label(str(b.author).get_slice(",", 0), plain, PAGE.x - 0.06, 0.02, Color.html("fbe9c0")); a.position = Vector3(0, 0.05, 0.004); on.add_child(a); return face

func _lines(t: String, width: int) -> String:
	var out: PackedStringArray = [""]
	for w in t.split(" "):
		if out[-1] != "" and out[-1].length() + w.length() + 1 > width: out.append(w)
		else: out[-1] = (out[-1] + " " + w).strip_edges()
	return "\n".join(out)

func _book(c: Node3D, b: Dictionary, p: Vector3, n: int) -> void:
	var it := Node3D.new(); Build.moves(it); it.position = p; it.rotation.x = -0.1; c.add_child(it); var face := _cover(b, n, it); _target(it, b, face, "book:" + str(b.id), 2.3)

func _target(it: Node3D, b: Dictionary, face: MeshInstance3D, id: String, reach: float) -> void:
	var sid := "book:" + str(b.id)
	host.add_target({"id": id, "node": it, "at": Vector3(0, PAGE.y * 0.5, 0), "reach": reach, "title": str(b.title), "text": "%s, %s\n%s" % [b.author, b.year, b.about], "verb": "take it", "empty_hand": true,
		"act": func() -> void: host.take({"id": id, "kind": "book", "book": b.id, "node": it, "title": str(b.title), "verb": "read it", "act": func() -> void: host.play_held({"id": sid}, face, PAGE), "away": "put it back", "grip": Vector3(0, PAGE.y * 0.5, 0), "size": 0.62, "pose": Transform3D(Basis.from_euler(Vector3(-0.25, -0.3, 0.06)), Vector3(0.2, -0.33, -0.5))}),
		"info": func() -> void: if host.js: host.js.info(sid)})

# ---------------------------------------------------------------- the desk and the tube

func _desk() -> void:
	var d := _put("desk", Vector3(2.75, 0, -1.75), -PI / 2); Build.solid(self, Vector3(2.75, 0.6, -1.75), Vector3(0.95, 1.2, 2.6)); Build.shade(self, Vector3(2.75, 0, -1.75), Vector2(1.3, 2.8))
	host.add_target({"id": "desk", "node": d, "at": Vector3(0, 1.15, 0.2), "reach": 2.6, "title": "The desk", "text": "Ask for a book and it comes down the tube. Bring one here to take it home.", "verb": "ask", "takes": ["book"], "take_verb": "check it out", "take_act": _checkout.bind(d), "act": func() -> void: host.sound("ding", d); if host.js: host.js.choose("The catalogue", JSON.stringify(books.values().map(func(b: Dictionary) -> Dictionary: return {"id": b.id, "title": b.title, "sub": "%s, %s" % [b.author, b.year], "group": b.shelf})))})
	tube = _put("tube_station", Vector3(HALF - 0.12, 0, -3.55), -PI / 2); Build.solid(self, Vector3(HALF - 0.5, 1.3, -3.55), Vector3(0.8, 2.6, 1.1)); for m: MeshInstance3D in tube.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count(): if m.get_surface_override_material(i) == Build.mat("glow_b", TINT): m.set_surface_override_material(i, Build.mat("glow_b", {"glow_b": "7dffc4"}))
	_sign(tube, "sign", "BOOK POST", plain, 0.62, 0.1, "2d2438", Vector3(0, 1.86, 0.8)); Build.shade(self, Vector3(HALF - 0.6, 0, -3.55), Vector2(1.1, 1.3))
	var at := tube.find_child("drop", true, false) as Node3D; if at: drop = at.position
	Build.moves(tube); capsule = _put("capsule", Vector3.ZERO, 0.0, TINT, tube); capsule.visible = false

## Something was picked from the catalogue: send it down.
func chosen(id: String) -> void:
	if not books.has(id): return
	if sent and host.held.get("node") == sent: host.held.from = null; sent = null      # it is in someone's hand: that one is theirs until they put it back
	if sent: _gone(sent); sent = null
	var b: Dictionary = books[id]; capsule.visible = true; var t := create_tween(); _whoosh()
	t.tween_method(func(k: float) -> void: capsule.position = Vector3(drop.x, lerpf(4.9, drop.y + 0.25, k), drop.z); capsule.rotation.y = k * 5.0, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(capsule, "position:y", drop.y + 0.36, 0.12).set_ease(Tween.EASE_OUT); t.tween_property(capsule, "position:y", drop.y + 0.25, 0.14).set_ease(Tween.EASE_IN); t.tween_interval(0.25)
	t.tween_callback(func() -> void:
		capsule.visible = false; sent = Node3D.new(); sent.position = drop + Vector3(0, 0.03, 0.02); sent.rotation.x = -0.32; tube.add_child(sent); var face := _cover(b, 0, sent); _target(sent, b, face, "sent", 3.6)
		sent.scale = Vector3.ONE * 0.2; create_tween().tween_property(sent, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

## Taking a book home: it lies down on the desk, gets its stamp, the bell rings, and the file is yours. The book itself goes back to its place.
func _checkout(d: Node3D) -> void:
	var h: Dictionary = host.held; var id := str(h.book); var b: Dictionary = books[id]; var n: Node3D = host.let_go(); n.reparent(d, true); host.busy = true; host.say(); var t := create_tween()
	t.tween_property(n, "transform", Transform3D(Basis.from_euler(Vector3(-PI / 2 + 0.05, 0, 0.12)), Vector3(-0.25, 1.19, 0.28)), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT); t.tween_interval(0.15)
	var stamp := Build.box(Vector3(-0.21, 1.6, 0.1), Vector3(0.07, 0.1, 0.05), "walnut", TINT); d.add_child(stamp); t.tween_property(stamp, "position:y", 1.27, 0.12).set_ease(Tween.EASE_IN); t.tween_callback(func() -> void: host.sound("thud", d)); t.tween_property(stamp, "position:y", 1.65, 0.25); t.tween_callback(stamp.queue_free); t.tween_interval(0.1)
	t.tween_callback(func() -> void: host.sound("ding", d); host.busy = false; if host.js: host.js.save("book:" + id); host.tell("%s is yours. No need to bring it back." % str(b.title).get_slice(";", 0), 6.0)); t.tween_interval(0.9)
	t.tween_callback(func() -> void: if is_instance_valid(h.from) and h.from != null: n.reparent(h.from, true); create_tween().tween_property(n, "transform", h.was, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT) else: n.queue_free())

func _gone(n: Node3D) -> void: host.targets = host.targets.filter(func(t: Dictionary) -> bool: return t.node != n); n.queue_free()

func _whoosh() -> void:
	if host.js and bool(host.js.quiet): return
	if hiss == null:
		var rate := 22050; var n := int(rate * 1.35); var bytes := PackedByteArray(); bytes.resize(n * 2); var low := 0.0; var rng := RandomNumberGenerator.new(); rng.seed = 5
		for i in n:
			var t := float(i) / rate; var a := (t / 1.1) if t < 1.1 else 0.0; low += (rng.randf_range(-1, 1) - low) * (0.06 + 0.22 * a); var thump := sin(TAU * 85.0 * (t - 1.1)) * exp(-(t - 1.1) * 22.0) if t > 1.1 else 0.0
			bytes.encode_s16(i * 2, int(clampf(low * a * a * 1.6 + thump * 0.8, -1, 1) * 15000))
		hiss = AudioStreamWAV.new(); hiss.format = AudioStreamWAV.FORMAT_16_BITS; hiss.mix_rate = rate; hiss.data = bytes
	var p := AudioStreamPlayer3D.new(); p.stream = hiss; p.volume_db = -8; tube.add_child(p); p.position = Vector3(0, 1.6, 0.3); p.play(); p.finished.connect(p.queue_free)
