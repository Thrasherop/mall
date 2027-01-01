extends Node3D
## The arcade, as a zone of the mall: two floors behind two fronts. Its rooms are models (parts/arcade). Which machine stands where is in
## stations.json there, by the games' ids; a game that isn't in it takes the next free place. The escalators are the mall's.

const Build := preload("res://kit/build.gd")
const Fun := preload("res://shops/fun.gd")
const Batch := preload("res://shops/batch.gd")
const Shell := preload("res://shops/arcade_shell.gd")
const UP := 6.0                      # the upper floor
const STEP := 1.75                   # a machine's place
const SCREEN := Vector2(0.76, 0.475)
const LIVE_SIZE := Vector2i(637, 359)   # an odd size, so live.js can recognise this texture
const WALL := -0.56                  # where the wall is, behind a machine
const M := "res://arcade/models/"
const DARK := {"dark": "150b26", "plum": "2a1547", "main": "3a1f6b", "accent": "ffb13d", "glow_a": "ff4fd8", "glow_b": "36e2ec", "glow_c": "ffd27a"}

var host: Node3D
var data := {}
var map := {}                        # stations.json
var floors: Array[Node3D] = []
# The things to play with that aren't computer games, and where one sits: model, floor, place, which way it looks, what stops people there.
const PROPS := [["claw", 1, [-4.534, -19.739], 6.23, [0.9, 2.1, 0.9], "CLAW"], ["claw", 1, [-2.795, -19.929], 6.23, [0.9, 2.1, 0.9], "CLAW"], ["claw", 1, [1.925, -20.024], -6.23, [0.9, 2.1, 0.9], "CLAW"], ["claw", 1, [3.665, -19.834], -6.23, [0.9, 2.1, 0.9], "CLAW"],
	["soda", 1, [5.404, -19.644], -6.23, [1.0, 2.0, 0.84], ""], ["hoops", 1, [-0.875, -14.0], 0.0, [1.2, 2.45, 1.7], "HOOPS"], ["hoops", 1, [0.875, -14.0], 0.0, [1.2, 2.45, 1.7], "HOOPS"], ["photo_booth", 2, [-9.68, -8.9], 104.07, [1.9, 2.15, 1.0], "PHOTOS"],
	["booth_bench", 1, [-10.72, -13.5], 104.07, [1.6, 0.46, 0.64], ""], ["snack_table", 1, [-9.75, -13.26], 104.07, [0.95, 0.75, 0.95], ""], ["booth_bench", 2, [-11.2, -14.9], 104.07, [1.6, 0.46, 0.64], ""], ["snack_table", 2, [-10.2, -14.65], 104.07, [0.95, 0.75, 0.95], ""]]
var covers := {}                     # url -> the materials waiting for it
var live_tex: ImageTexture
var live_id := ""
var live_mats := {}
var lights: Array[OmniLight3D] = []
var boxes: Array[Dictionary] = []     # machines whose own box is still to be fetched, see docs/CABINET.md
var fetching := 0
var table := {}                      # the table at the entrance: its picture turns to whoever stands at it
var pixel: Font = preload("res://arcade/fonts/PressStart2P-Regular.ttf")
var neon: Font = preload("res://arcade/fonts/Monoton-Regular.ttf")
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")
var wide: Font = preload("res://arcade/fonts/Audiowide-Regular.ttf")

func inside(p: Vector3) -> bool: return p.z < 0.2 and p.z > -21.4 and absf(p.x) < 8.2 - p.z * 0.25 and p.y > -1.0 and p.y < UP * 2.0 - 0.6
func mood() -> Dictionary: return {"sky": Color(0.02, 0.01, 0.05), "ambient": Color(0.74, 0.63, 1.0), "energy": 1.32, "fog": Color(0.09, 0.03, 0.16), "fog_density": 0.012}

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Arcade"; map = Batch.read(Shell.DIR + "stations.json"); for f in 2: var n := Node3D.new(); n.name = "Floor %d" % (f + 1); add_child(n); floors.append(n)
	Shell.new().build(h.hall, floors); Batch.forget()
	live_tex = ImageTexture.create_from_image(Image.create(LIVE_SIZE.x, LIVE_SIZE.y, false, Image.FORMAT_RGBA8))
	var known := {}; var cmp: Variant = d.get("compare")
	for g: Dictionary in d.get("games", []): known[str(g.id)] = g
	if cmp is Dictionary:
		for e: Dictionary in cmp.entries:
			var g: Dictionary = known.get(e.id, {}); known["entry:" + str(e.id)] = {"id": g.get("id", ""), "entry": e.id, "title": e.title, "tagline": str(g.get("tagline", e.get("note", ""))), "model": e.model, "cover": e.cover, "colors": g.colors if g.get("colors") else _model_colors(e.model), "live": g.get("live", false), "cabinet": e.get("cabinet")}
	var left: Array = d.layout.places.filter(func(p: Dictionary) -> bool: return p.id != null).map(func(p: Dictionary) -> String: return str(p.id)); var free := []
	for p: Dictionary in map.places:
		if p.state == "reserve": free.append(p); continue
		var id := str(p.id) if p.id else ""; var g: Dictionary = known.get(id, {}) if id in left else {}; left.erase(id); _machine(p, g)
	free = free.filter(func(p: Dictionary) -> bool: return not PROPS.any(func(q: Array) -> bool: return q[1] == int(p.floor) and Vector2(q[2][0] - p.at[0], q[2][1] - p.at[1]).length() < 2.0))
	for id: String in left: if known.has(id) and not free.is_empty(): _machine(free.pop_front(), known[id])      # a game that is newer than the plan
	for p: Array in PROPS: _prop({"model": p[0], "floor": p[1], "at": p[2], "turn": p[3], "size": p[4], "sign": p[5]})
	for p: Dictionary in map.props: if p.model == "stool": host.add_seat(_node(p), [Vector3(0, 0.7, 0)], {"title": "Stool"})
	_lights()

func _machine(p: Dictionary, g: Dictionary) -> void:
	var c := _node(p)
	if p.stand == "table" and _own_box(g) and g.cabinet.kind == "table": _table(c, g)
	else: _cabinet(c, g)

## The best scores of every game: { "skyhop": [{ "name", "score", "date" }] }. The mall sends them when its shared service is there, and an
## empty list when it goes. Each machine then says who is first.
func scores(all: Dictionary) -> void:
	for t: Dictionary in host.targets:
		var l: Variant = all.get(str(t.get("id", ""))); if not is_instance_valid(t.node) or not is_ancestor_of(t.node) or not (l is Array or t.has("plain")): continue
		if not t.has("plain"): t["plain"] = str(t.get("text", ""))
		t.text = str(t.plain) + ("\nHigh score: %s %s" % [l[0].name, _thousands(int(l[0].score))] if l is Array and not l.is_empty() else "")

func _thousands(n: int) -> String:
	var s := str(n); var i := s.length() - 3
	while i > 0: s = s.insert(i, ","); i -= 3
	return s

func _model_colors(m: String) -> Array:
	var l := m.to_lower()
	return ["#5b2f22", "#ff9e6b"] if "claude" in l else ["#2b2f4a", "#a9b8ff"] if "oss" in l else ["#0f3d38", "#6be8c0"]

## An empty node at a place of the plan.
func _node(p: Dictionary) -> Node3D: var c := Node3D.new(); c.position = Vector3(p.at[0], UP if int(p.floor) == 2 else 0.0, p.at[1]); c.rotation.y = deg_to_rad(float(p.get("turn", 0.0))); floors[int(p.floor) - 1].add_child(c); return c
func _part(n: String, p: Dictionary, tint := DARK) -> Node3D: var c := _node(p); c.add_child(Build.piece(M + n + ".glb", tint, Vector3(0.5, 1.0, 0.5))); return c

func _prop(p: Dictionary) -> void:
	var c := _part(str(p.model), p); var mid := Vector3(0, 0, -0.4) if p.model == "hoops" else Vector3.ZERO; Build.solid(c, mid + Vector3(0, p.size[1] * 0.5, 0), Vector3(p.size[0], p.size[1], p.size[2])); Build.shade(c, mid, Vector2(p.size[0], p.size[2]), 0.6)
	if p.model in ["soda", "hoops", "claw"]: var fun := Fun.new(); Build.moves(fun); c.add_child(fun); _newer(str(p.model), c.get_child(0)); fun.setup(host, str(p.model), c.get_child(0)); host.makers.merge(host.hall.things.kit.makers(), true)
	if p.model == "booth_bench": Build.solid(c, Vector3(0, 0.76, -0.2), Vector3(1.6, 0.58, 0.24)); host.add_seat(c, [Vector3(-0.4, 0.46, -0.05), Vector3(0.4, 0.46, -0.05)])
	var at := c.find_child("sign", true, false) as Node3D
	if at and p.get("sign"): var l := Build.label(str(p.sign), neon, p.size[0] * 0.62, 0.24 if p.size[0] > 1.5 else 0.12, Color.html("ffd27a"), 1.2); l.position = at.position + Vector3(0, 0, 0.012); c.add_child(l)

## The claw's prizes, the ball and the can are the new ones, in the old ones' places.
func _newer(what: String, machine: Node3D) -> void:
	var kit: RefCounted = host.hall.things.kit
	for n: String in {"claw": ["prize_1", "prize_2", "prize_3", "prize_4", "prize_5", "prize_6"], "hoops": ["ball"], "soda": ["can"]}[what]:
		var old := machine.find_child(n, true, false) as MeshInstance3D; if old: old.mesh = kit.options[n][0]; for i in old.mesh.get_surface_count(): old.set_surface_override_material(i, kit.options[n][1])

# ---------------------------------------------------------------- the machines

func _own_box(d: Dictionary) -> bool: return d.get("cabinet") is Dictionary

func _cabinet(c: Node3D, d: Dictionary) -> void:
	if d.is_empty():
		_block(c, 1.94, 0.46); var w := _shared("cabinet_worn", {"main": "2a2733", "accent": "4a4558"}); c.add_child(w); var at := w.find_child("text", true, false) as Node3D
		if at: var t := Build.label("YOUR GAME\nHERE", plain, 0.4, 0.2, Color.html("2a2733")); t.transform = at.transform.orthonormalized().translated_local(Vector3(0, 0, 0.006)); t.basis = Basis(Vector3.RIGHT, Vector3(0, 0.9813, -0.1927), Vector3(0, 0.1927, 0.9813)); c.add_child(t)
		return
	var accent := Color.html((d.colors if d.get("colors") else ["#222233", "#ff4fd8"])[1]); var mat := _screen_mat(accent, d.get("cover")); var spot := {}
	if _own_box(d):
		var k: Dictionary = d.cabinet; _block(c, k.max[1], k.max[2]); _own(c, d, k, mat, spot); _pool(c, accent, float(k.max[2]) + 0.45)
	else: _block(c, 1.94, 0.46); _standard(c, d, mat, spot); _pool(c, accent, 0.95)
	var id: String = d.id if d.get("id", "") != "" else "entry:" + str(d.entry); var playable: bool = d.get("id", "") != "" and d.get("url", "here") != null
	var t := {"id": id, "node": c, "at": Vector3(0, clampf(spot.screen.position.y, 1.2, 1.45), maxf(spot.screen.position.z, 0.3)), "reach": 2.7, "title": str(d.title), "text": str(d.get("tagline", "")) if d.get("tagline") else "", "verb": "play" if playable else "",
		"info": func() -> void: if host.js: host.js.info(id)}
	if playable:
		t["act"] = func() -> void: _coin(); _live(""); host.play({"id": id}, spot.screen, spot.size)
		t["warm"] = func() -> void: if host.js: host.js.warm(id)
	else:
		t["verb"] = "read about it"; t["act"] = t["info"]; t["info"] = null
	if d.get("live") and playable: live_mats[id] = [mat, c]
	host.add_target(t)

## Solid from the wall to the machine's front and as wide as its place, so nobody gets stuck beside or behind one. High enough not to be jumped onto.
func _block(c: Node3D, high: float, front: float) -> void:
	var h := maxf(high, 1.3); Build.solid(c, Vector3(0, h * 0.5, (WALL + front) * 0.5), Vector3(STEP, h, front - WALL))

func _screen_mat(accent: Color, cover: Variant) -> ShaderMaterial:
	var mat := ShaderMaterial.new(); mat.shader = preload("res://arcade/shaders/screen.gdshader")
	var g := Gradient.new(); g.set_color(0, accent * 0.35); g.set_color(1, Color(0.02, 0.01, 0.05)); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_to = Vector2(0, 1); gt.width = 8; gt.height = 32; mat.set_shader_parameter("tex", gt)
	if cover: covers.get_or_add(str(cover), []).append(mat)
	return mat

func _screen(parent: Node3D, at: Transform3D, size: Vector2, mat: Material, spot: Dictionary) -> void:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = size; m.mesh = q; m.transform = at; m.material_override = mat; parent.add_child(m); spot.screen = m; spot.size = size

func _pool(c: Node3D, accent: Color, z: float) -> void:
	var pool := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.7, 1.5); pool.mesh = pm; pool.position = Vector3(0, 0.015, z); var ps := StandardMaterial3D.new(); ps.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ps.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var pg := Gradient.new(); pg.set_color(0, accent * 0.34); pg.set_color(1, Color.BLACK); var pt := GradientTexture2D.new(); pt.gradient = pg; pt.fill = GradientTexture2D.FILL_RADIAL; pt.fill_from = Vector2(0.5, 0.35); pt.fill_to = Vector2(0.5, 0.95); pt.width = 64; pt.height = 64; ps.albedo_texture = pt; pool.material_override = ps; c.add_child(pool)

## One of the two cabinets that belong to no game, in these colours: its pictures of grain and wear stay, only what is under them changes.
func _shared(n: String, tint: Dictionary) -> Node3D:
	var m: Node3D = (load(M + n + ".glb") as PackedScene).instantiate(); for o: String in ["screen", "title", "title_back", "maker"]: var x := m.find_child(o, true, false) as Node3D; if x: x.visible = false
	var all: Array = m.find_children("*", "MeshInstance3D", true, false); if m is MeshInstance3D: all.append(m)
	for o: MeshInstance3D in all: for i in o.mesh.get_surface_count(): var k := o.mesh.surface_get_material(i) as StandardMaterial3D; if k: var s := k.duplicate() as StandardMaterial3D; if tint.has(k.resource_name): s.albedo_color = Color.html(tint[k.resource_name]) * 1.6; _lit(s); o.set_surface_override_material(i, s)
	return m

## Nothing to mirror in here: real metal would be black. What glows shines, and the rest keeps its colours in the purple light.
func _lit(s: StandardMaterial3D) -> void:
	s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.metallic = minf(s.metallic, 0.6); s.roughness = maxf(s.roughness, 0.3)
	if s.resource_name.begins_with("glow"): s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = s.albedo_color * 1.1; s.disable_fog = true
	else: s.emission_enabled = true; s.emission = s.albedo_color; s.emission_texture = s.albedo_texture; s.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY if s.albedo_texture else BaseMaterial3D.EMISSION_OP_ADD; s.emission_energy_multiplier = 0.32

## The cabinet of a game that brings none.
func _standard(c: Node3D, d: Dictionary, mat: Material, spot: Dictionary) -> void:
	var look: Array = d.colors if d.get("colors") else ["#222233", "#ff4fd8"]; var accent: String = look[1]
	var m := _shared("cabinet", {"main": look[0], "accent": accent, "glow_a": accent}); c.add_child(m)
	var old := m.find_child("screen", true, false) as Node3D; if old: old.visible = false
	_screen(c, Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0.9813, -0.1927), Vector3(0, 0.1927, 0.9813)), Vector3(0, 1.28, 0.095)), SCREEN, mat, spot)
	var title := Build.label(str(d.title).to_upper(), pixel, 0.72, 0.085, Color.html(accent).lightened(0.2), 1.25); title.position = Vector3(0, 1.755, 0.262); c.add_child(title)
	if d.get("model"): var by := Build.label(d.model, plain, 0.7, 0.05, Color.WHITE); by.position = Vector3(0, 1.66, 0.262); c.add_child(by)

## A game's own box. Where its screen and signs are is in the catalog, so everything works before the model itself has arrived.
func _own(c: Node3D, d: Dictionary, k: Dictionary, mat: Material, spot: Dictionary) -> void:
	var body := Node3D.new(); body.visible = false; Build.moves(body); c.add_child(body); _screen(body, _plate(k.screen), Vector2(k.screen.w, k.screen.h), mat, spot)
	var accent := Color.html((d.colors if d.get("colors") else ["#222233", "#ff4fd8"])[1]); var f: Font = {"neon": neon, "round": plain, "wide": wide}.get(str(k.get("font")), pixel); var tint := Color.html(k.title_color) if k.get("title_color") else accent.lightened(0.2)
	for n: String in ["title", "title_back"]: if k.get(n): _letter(body, k[n], str(d.title).to_upper(), f, tint, 1.25)
	if k.get("maker") and d.get("model"): _letter(body, k.maker, str(d.model), plain, Color.html(k.maker_color) if k.get("maker_color") else Color.WHITE, 1.0)
	boxes.append({"url": str(k.url), "c": c, "body": body, "d": d, "mat": mat, "spot": spot})

func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func _plate(p: Dictionary) -> Transform3D: return Transform3D(Basis(_v(p.right), _v(p.up), _v(p.out)), _v(p.at))
func _letter(to: Node3D, p: Dictionary, t: String, f: Font, col: Color, glow: float) -> void: var l := Build.label(t, f, p.w, p.h, col, glow); l.transform = _plate(p); to.add_child(l)

## Fetches the boxes, the nearest first and three at a time.
func _fetch_boxes(p: Vector3) -> void:
	while fetching < 3 and not boxes.is_empty():
		var best := 0
		for i in boxes.size(): if (boxes[i].c as Node3D).position.distance_squared_to(p) < (boxes[best].c as Node3D).position.distance_squared_to(p): best = i
		var b: Dictionary = boxes.pop_at(best); fetching += 1; var r := HTTPRequest.new(); r.accept_gzip = false; r.download_chunk_size = 1 << 23; add_child(r)      # the browser has unpacked it already
		r.request_completed.connect(func(_a: int, code: int, _h: PackedStringArray, bytes: PackedByteArray) -> void: r.queue_free(); fetching -= 1; _arrived(b, _model(bytes) if code == 200 else null))
		if r.request(host.js.absolute(str(data.get("base", "../")) + b.url)) != OK: r.queue_free(); fetching -= 1; _arrived(b, null)

func _model(bytes: PackedByteArray) -> Node3D:
	var doc := GLTFDocument.new(); var state := GLTFState.new(); if doc.append_from_buffer(bytes, "", state) != OK: return null
	var m := doc.generate_scene(state) as Node3D; if m == null: return null
	for n: String in ["screen", "title", "title_back", "maker"]: var o := m.find_child(n, true, false) as Node3D; if o: o.visible = false
	for o: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in o.mesh.get_surface_count():
			var s := o.mesh.surface_get_material(i) as StandardMaterial3D; if s: _lit(s)
	return m

## The box is here. If it couldn't be fetched, the standard one stands in.
func _arrived(b: Dictionary, m: Node3D) -> void:
	if m: b.body.add_child(m); b.body.visible = true; return
	if b.d.cabinet.kind == "table": b.body.visible = true; b.body.add_child(Build.box(Vector3(0, 0.38, 0), Vector3(b.d.cabinet.max[0] * 2.0, 0.7, b.d.cabinet.max[2] * 2.0), "plum", DARK)); return
	b.body.queue_free(); _standard(b.c, b.d, b.mat, b.spot)

## The game at the entrance: a table you walk around, with the game lying in its top.
func _table(c: Node3D, d: Dictionary) -> void:
	var k: Dictionary = d.cabinet; var spot := {}; var mat := _screen_mat(Color.html(d.colors[1]), d.get("cover")); mat.set_shader_parameter("scan", 0.0)
	_own(c, d, k, mat, spot); var low := _v(k.min); var high := _v(k.max); Build.solid(c, Vector3((low.x + high.x) * 0.5, 0.65, (low.z + high.z) * 0.5), Vector3(high.x - low.x, 1.3, high.z - low.z)); Build.shade(c, Vector3.ZERO, Vector2(high.x - low.x, high.z - low.z), 0.8)
	table = {"screen": spot.screen, "base": spot.screen.transform, "c": c, "back": false, "mat": mat}
	_light(c.position + Vector3(0, 2.7, 0), 5.0, 1.9, Color.html("ffe2b8"))
	var id: String = d.id
	host.add_target({"id": id, "node": c, "at": Vector3(0, high.y, 0), "reach": 3.0, "title": str(d.title), "text": str(d.tagline), "verb": "play", "act": func() -> void: _coin(); _live(""); host.play({"id": id}, spot.screen, spot.size),
		"info": func() -> void: if host.js: host.js.info(id), "warm": func() -> void: if host.js: host.js.warm(id)})

## Whoever stands behind the table sees the picture the right way up too: it fades, turns and comes back.
func _turn_table(p: Vector3) -> void:
	var off: float = ((table.c as Node3D).transform.affine_inverse() * p).z; var back: bool = off < (0.25 if table.back else -0.25)
	if back == table.back: return
	table.back = back; var goal: Transform3D = table.base * Transform3D(Basis(Vector3.BACK, PI if back else 0.0), Vector3.ZERO); var t := create_tween()
	t.tween_method(func(v: float) -> void: table.mat.set_shader_parameter("power", v), 1.0, 0.0, 0.18); t.tween_callback(func() -> void: table.screen.transform = goal); t.tween_method(func(v: float) -> void: table.mat.set_shader_parameter("power", v), 0.0, 1.0, 0.25)

# ---------------------------------------------------------------- the building

func _light(p: Vector3, far: float, much: float, c: Color) -> void: var o := OmniLight3D.new(); o.position = p; o.omni_range = far; o.light_energy = much; o.light_color = c; o.light_specular = 0.3; add_child(o); lights.append(o)

func _lights() -> void:
	var pink := Color(1, 0.55, 0.9); var blue := Color(0.5, 0.75, 1)
	for z: float in [-3.0, -9.0, -14.5, -19.0]: _light(Vector3(-5.2, 3.6, z), 8.5, 2.7, pink); _light(Vector3(2.4, 3.6, z), 8.5, 2.5, blue)
	for z: float in [-3.0, -9.5, -14.0, -18.5]: _light(Vector3(-5.2, UP + 3.4, z), 8.5, 1.9, blue); _light(Vector3(2.2, UP + 3.4, z), 8.5, 1.8, pink)

func watch(p: Vector3, is_here: bool) -> void:
	visible = is_here or p.z > -0.5; var near := is_here or visible and p.length() < 22.0      # from across the hall one sees the rooms; the machines are fetched for whoever comes closer
	var up := p.y > UP - 1.0; floors[1].visible = up or p.z > -0.5 or p.z > -9.0 or p.x > 4.0; floors[0].visible = not up or p.z > -0.5 or p.z > -14.0 or p.x > 2.0
	if near and not boxes.is_empty() and host.js: _fetch_boxes(p)
	if near and not covers.is_empty() and host.js: _fetch_covers()
	if near and not table.is_empty() and not host.busy: _turn_table(p)
	for l in lights: l.visible = near and l.position.distance_to(p) < 17.0
	var want := ""
	if is_here and not host.busy:
		for id: String in live_mats: if (live_mats[id][1] as Node3D).position.distance_to(p) < 4.2: want = id
	if want != live_id and not host.busy: _live(want)

func _fetch_covers() -> void:
	var todo := covers; covers = {}
	for u: String in todo: Build.picture(self, host.js.absolute(str(data.get("base", "../")) + u), func(t: Texture2D) -> void: for m: ShaderMaterial in todo[u]: m.set_meta("cover", t); m.set_shader_parameter("tex", t))

func _live(id: String) -> void:
	if live_id != "" and live_mats[live_id][0].has_meta("cover"): live_mats[live_id][0].set_shader_parameter("tex", live_mats[live_id][0].get_meta("cover"))
	live_id = id
	if id != "": live_mats[id][0].set_shader_parameter("tex", live_tex)
	if host.js: host.js.live(id)

func _coin() -> void:
	if host.js and bool(host.js.quiet): return
	var rate := 22050; var n := int(rate * 0.5); var bytes := PackedByteArray(); bytes.resize(n * 2)
	for i in n: var t := float(i) / rate; bytes.encode_s16(i * 2, int((1.0 if fmod(t * (988.0 if t < 0.08 else 1319.0), 1.0) < 0.5 else -1.0) * 8000.0 * exp(-t * 6.0)))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.data = bytes; var p := AudioStreamPlayer.new(); p.stream = w; p.volume_db = -16; add_child(p); p.play(); p.finished.connect(p.queue_free)
