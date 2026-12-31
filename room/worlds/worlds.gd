extends Node3D
## Block by Block: a storeroom with a chest for every Minecraft world the worlds service offers.
## One of them can have a golden chest of its own at the far end (public/worlds.json).
## The list is asked for when someone comes in. Opening a chest hands over to the page (site/worlds/shop.js).

const Build := preload("res://kit/build.gd")
const M := "res://worlds/models/"
const HALF := 3.4
const HIGH := 3.25
const BAY := 2.0
const FIRST := -4.6                  # where the chests begin
const STEP := 1.9
const PRIZE := 2.6                   # room for the special one at the end
const TINT := {"stone_a": "6e6f78", "stone_b": "5c5d66", "plank_a": "a9793f", "plank_b": "946733", "earth": "7a5333", "grass": "5fa043", "sand": "dcc98f", "end": "e3e0a3", "glow_a": "ffd9a0", "glow_b": "7fe0ff", "glow_c": "ffc861", "dark": "1b1a2b", "terracotta": "8a2f2a", "plum": "3a2350",
	"gold_a": "d79a1e", "gold_b": "ffd24a", "stone_dark": "2a2a36", "stone_mid": "3c3c4b", "shoe_white": "f4f2ec", "shoe_black": "15151a", "shoe_sole": "e9e1cf", "shoe_lace": "ffffff", "shoe_lining": "2b2b33", "shoe_gold": "d9a520",
	"chest_rim": "321c14", "chest_grain": "99551e", "chest_oak": "c17a2d", "chest_honey": "db953b", "chest_light": "f0b452", "chest_iron": "d8e0e4", "chest_steel": "596271",
	"gold_rim": "512906", "gold_edge": "875010", "gold_ochre": "b4740d", "gold_light": "ffea84", "gold_clasp": "ffe890", "gold_flash": "fffde2", "gold_shade": "ab6915"}
const ISLES: Array[String] = ["isle_grass", "isle_nether", "isle_end"]

var host: Node3D
var data := {}
var body: Node3D                     # everything whose size depends on how many worlds there are
var bays := 0
var chests := {}                     # id -> {lid, isle, open}
var worlds: Array = []
var is_open := true
var asked := -INF
var failed := false
var here_now := false
var said := ""
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func inside(p: Vector3) -> bool: return absf(p.x) < HALF and p.z < 0.2 and p.z > -BAY * bays - 0.2 and p.y > -1.0 and p.y < 4.0
func mood() -> Dictionary: return {"sky": Color.html("1b1a2b"), "ambient": Color.html("ffe3bd"), "energy": 0.72, "sun": 0.3, "fill": 0.2, "fog": Color.html("241a14"), "fog_density": 0.008}

func build(h: Node3D, d: Dictionary) -> void: host = h; data = d; name = "Worlds"; _raise([])

func _put(n: String, p: Vector3, turn := 0.0, on: Node3D = body) -> Node3D: var m := Build.piece(M + n + ".glb", TINT, Vector3(0.4, 0.4, 0.4)); _glow(m); m.position = p; m.rotation.y = turn; on.add_child(m); return m
## Two names shine here that the kit doesn't know.
func _glow(m: Node3D) -> void:
	for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in x.mesh.get_surface_count(): var s := x.mesh.surface_get_material(i); var n := s.resource_name.get_slice(".", 0) if s else ""; if n in ["lava", "portal"]: x.set_surface_override_material(i, Build.mat("glow_" + n, {"glow_lava": "ff8a2a", "glow_portal": "a64dff"}))
func _sign(on: Node3D, spot: String, t: String, w: float, h: float, c: String) -> void: var at := on.find_child(spot, true, false) as Node3D; if at: var l := Build.label(t, plain, w, h, Color.html(c), 1.0); l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, 0, 0.012)); on.add_child(l)

## Builds the room for this list: a chest per world, left and right in turn, and as long as it needs to be.
func _raise(list: Array) -> void:
	if body: host.targets = host.targets.filter(func(t: Dictionary) -> bool: return not body.is_ancestor_of(t.node)); body.queue_free()
	worlds = list; chests = {}; var prize: Variant = null; var how := {}
	for x: Dictionary in data.get("special", []): for w: Dictionary in list: if str(w.id) == str(x.id): prize = w; how = x
	if prize != null: list = list.filter(func(w: Dictionary) -> bool: return w != prize)
	body = Node3D.new(); body.set_meta("joins", Vector3(40, 40, 18)); add_child(body); var rows := ceili(maxi(list.size(), 6) / 2.0); bays = ceili((-FIRST + rows * STEP + 1.4 + (PRIZE if prize != null else 0.0)) / BAY); var end := -BAY * bays
	for i in bays:
		for s in 2: _put("blocks_bay", Vector3(0, 0, -BAY * (i + 0.5)), PI * s)
		if i % 2 == 1 and i < bays - 1: _put("lantern", Vector3(0, HIGH - 0.02, -BAY * (i + 0.5))); var o := OmniLight3D.new(); o.position = Vector3(0, 2.3, -BAY * (i + 0.5)); o.omni_range = 6.0; o.light_energy = 1.3; o.light_color = Color.html("ffc27a"); body.add_child(o)
	var wall := _put("blocks_end", Vector3(0, 0, end)); _sign(wall, "sign", str(data.get("title", "Block by Block")), 2.4, 0.26, "4a2f16")
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(HALF * 2, -end); fl.mesh = pm; fl.position = Vector3(0, 0, end * 0.5); var fm := ShaderMaterial.new(); fm.shader = preload("res://worlds/shaders/cobble.gdshader"); fl.material_override = fm; body.add_child(fl)
	Build.solid(body, Vector3(0, -0.25, end * 0.5), Vector3(HALF * 2 + 1, 0.5, -end + 0.4)); Build.solid(body, Vector3(0, HIGH, end * 0.5), Vector3(HALF * 2 + 1, 0.5, -end));      # down to the beams, or someone jumping on a chest has them in the eyes
	Build.solid(body, Vector3(0, 1.6, end + 0.2), Vector3(HALF * 2, 3.4, 0.8))
	for s: float in [-1.0, 1.0]: body.add_child(Build.box(Vector3(s * 3.33, 3.12, end * 0.5), Vector3(0.24, 0.3, -end), "plank_b", TINT)); Build.solid(body, Vector3(s * (HALF + 0.1), 1.6, end * 0.5), Vector3(0.6, 3.4, -end)); Build.solid(body, Vector3(s * 2.25, 1.6, -0.06), Vector3(2.4, 3.3, 0.2)); body.add_child(Build.box(Vector3(s * 2.25, HIGH * 0.5, -0.06), Vector3(2.4, HIGH, 0.12), "plank_b", TINT))
	body.add_child(Build.box(Vector3(0, 2.68, -0.06), Vector3(2.12, 1.14, 0.12), "plank_b", TINT)); Build.solid(body, Vector3(0, 2.7, -0.06), Vector3(2.1, 1.14, 0.2))
	var desk := _put("blocks_counter", Vector3(-2.35, 0, -2.3), PI / 2); _sign(desk, "sign", "FRONT DESK", 1.35, 0.18, "4a2f16"); Build.solid(body, Vector3(-2.35, 0.5, -2.3), Vector3(0.8, 1.0, 2.0)); Build.shade(body, Vector3(-2.35, 0, -2.3), Vector2(1.0, 2.3))
	host.add_target({"id": "worlds:desk", "node": desk, "at": Vector3(0, 1.1, 0.2), "reach": 2.6, "title": "Front desk", "text": "A world is only for people who played on it, so the shop asks your player name once.", "verb": "change my player name", "act": func() -> void: host.sound("ding", desk); if host.js: host.js.worldName()})
	var board := _put("blocks_board", Vector3(2.55, 0, -2.0), -PI / 2); Build.solid(body, Vector3(2.55, 0.9, -2.0), Vector3(0.3, 1.8, 1.3)); _notice(board)
	host.add_target({"id": "worlds:help", "node": board, "at": Vector3(0, 1.35, 0.1), "reach": 2.6, "title": "How to open a world at home", "text": "", "verb": "read", "act": func() -> void: if host.js: host.js.worldHelp()})
	for i in list.size(): _chest(list[i], i)
	if prize != null: _prize(prize, str(how.model), end)
	elif list.is_empty(): _put("cart", Vector3(0, 0, FIRST - 2.4), 0.3); Build.solid(body, Vector3(0, 0.5, FIRST - 2.4), Vector3(2.0, 1.0, 1.0))

func _notice(b: Node3D) -> void:
	var at := b.find_child("face", true, false) as Node3D; if at == null: return
	var l := Label3D.new(); l.text = "TAKING A WORLD HOME\n\n1. Open a chest and give your player name.\n2. Unzip what you get.\n3. Put the folder into Minecraft's \"saves\" folder.\n\nYour items come with you."; l.font_size = 48; l.pixel_size = 0.0011; l.outline_size = 0; l.width = 980; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.modulate = Color.html("4a2f16"); l.double_sided = false; l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, 0, 0.012)); b.add_child(l)

func _size(n: float) -> String: return "%.1f GB" % (n / 1e9) if n >= 1e9 else "%d MB" % maxi(1, roundi(n / 1e6))

## The one that means most: a golden chest on a podium at the end of the hall, and above it something from that world, slowly turning.
func _prize(w: Dictionary, model: String, end: float) -> void:
	var n := Node3D.new(); n.position = Vector3(0, 0, end + 0.62); body.add_child(n); var foot := _put("gold_pedestal", Vector3.ZERO, 0.0, n); _gild(foot); var name_ := str(w.name); var cut := name_.find(" (")
	var at := foot.find_child("sign", true, false) as Node3D; var words: Array = [[name_, 0.2, 0.0]] if cut < 0 else [[name_.left(cut), 0.155, 0.05], [name_.substr(cut + 1), 0.072, -0.088]]
	if at: for t: Array in words: var l := Build.label(t[0], plain, 1.24, t[1], Color.html("ffd97a"), 1.15); l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, t[2], 0.008)); n.add_child(l)
	Build.solid(n, Vector3(0, 0.31, 0.57), Vector3(1.9, 0.62, 1.15)); var c := _put("gold_chest", Vector3(0, 0.625, 0.07), 0.0, n); _gild(c); Build.solid(n, Vector3(0, 0.99, 0.42), Vector3(1.05, 0.74, 0.72)); Build.shade(n, Vector3(0, 0, 0.6), Vector2(2.2, 1.5))
	var thing := Build.moves(_put(model, Vector3(0, 2.06, 0.5), 0.6, n)) as Node3D; _gild(thing); var lid := Build.moves(c.find_child("lid", true, false)); chests[str(w.id)] = {"lid": lid, "isle": thing, "node": n, "open": 0.0, "at": 2.06}
	var o := OmniLight3D.new(); o.position = Vector3(0, 2.75, 1.7); o.omni_range = 4.2; o.light_energy = 1.5; o.light_color = Color.html("ffe0a0"); n.add_child(o); _offer(w, n, 1.25, 0.9, 3.2)

## Gold shines a little by itself: there is nothing in here for it to mirror.
func _gild(m: Node3D) -> void:
	for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in x.mesh.get_surface_count():
			var s := x.mesh.surface_get_material(i); var n := s.resource_name.get_slice(".", 0) if s else ""; if not (n.begins_with("gold") or n in ["shoe_gold", "shoe_white", "shoe_black"]): continue
			var g := (Build.mat(n, TINT) as StandardMaterial3D).duplicate() as StandardMaterial3D
			if n.contains("gold"): g.metallic = 0.45; g.roughness = 0.22; g.metallic_specular = 0.9; g.emission_enabled = true; g.emission = g.albedo_color; g.emission_energy_multiplier = 0.2
			else: g.roughness = 0.42; g.emission_enabled = true; g.emission = g.albedo_color; g.emission_energy_multiplier = 0.1
			x.set_surface_override_material(i, g)

func _chest(w: Dictionary, i: int) -> void:
	var s := -1.0 if i % 2 == 0 else 1.0; var n := Node3D.new(); n.position = Vector3(s * 3.12, 0, FIRST - floorf(i / 2.0) * STEP); n.rotation.y = -s * PI / 2; body.add_child(n)
	var foot := _put("pedestal", Vector3.ZERO, 0.0, n); _sign(foot, "sign", str(w.name).left(28), 0.88, 0.13, "4a2f16"); var c := _put("chest", Vector3(0, 0.5, 0.09), 0.0, n); Build.solid(n, Vector3(0, 0.6, 0.4), Vector3(1.15, 1.2, 0.85)); Build.shade(n, Vector3(0, 0, 0.45), Vector2(1.4, 1.2))
	var isle := _put(ISLES[hash(str(w.id)) % ISLES.size()], Vector3(0, 1.62, 0.4), i * 1.3, n); isle.scale = Vector3.ONE * 1.25; Build.moves(isle); Build.moves(c.find_child("lid", true, false)); chests[str(w.id)] = {"lid": c.find_child("lid", true, false), "isle": isle, "node": n, "open": 0.0, "at": 1.62 + 0.04 * (i % 3)}
	_offer(w, n, 1.1, 0.5, 2.6)

## What the prompt at a chest says, and what E does there.
func _offer(w: Dictionary, n: Node3D, high: float, out: float, reach: float) -> void:
	var id := str(w.id); var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]; var d := str(w.changed).split("-"); var day := "%s %d, %s" % [months[int(d[1]) - 1], int(d[2]), d[0]] if d.size() == 3 else ""
	var text := "%s%s%s. Last played %s." % [str(w.group) + ". " if w.get("group") else "", _size(float(w.bytes)), ", Minecraft " + str(w.version) if w.get("version") else "", day] + ("\nIn use right now, so the copy could have damaged parts." if w.running else "") + ("" if is_open else "\n" + said)
	host.add_target({"id": "world:" + id, "node": n, "at": Vector3(0, high, out), "reach": reach, "title": str(w.name), "text": text, "verb": "take a copy" if is_open else "", "act": func() -> void: if host.js and is_open: host.js.world(id)})

# ---------------------------------------------------------------- the list, and what moves

func _ask() -> void:
	if host.js == null: return
	asked = Time.get_ticks_msec() / 1000.0; var r := HTTPRequest.new(); r.timeout = 25.0; r.accept_gzip = false; r.download_chunk_size = 1 << 23; add_child(r)
	r.request_completed.connect(func(_a: int, code: int, _h: PackedStringArray, bytes: PackedByteArray) -> void:
		r.queue_free(); var d: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if code == 200 else null; var was := is_open; var before := said; var list: Array = []
		failed = not d is Dictionary
		if d is Dictionary: is_open = bool(d.open); said = str(d.get("message", "")); list = d.worlds
		else: is_open = false; said = "The storeroom can't be reached right now."; list = worlds
		if list != worlds or is_open != was or said != before: _raise(list); host.join(body)
		if here_now: _tell())
	r.request(host.js.absolute(str(data.get("base", "../worlds/")) + "list"))

## The line under the prompts, for as long as you are in here.
func _tell() -> void: host.note = said if not is_open else "" if not worlds.is_empty() or asked < 0.0 else "No worlds here yet."; host.say()

func watch(p: Vector3, is_here: bool) -> void:
	visible = p.z < 8.0 and absf(p.x) < 14.0 and absf(p.y) < 3.0; var came := is_here and not here_now; if here_now and not is_here: host.note = ""
	here_now = is_here; if came: _tell()
	var now := Time.get_ticks_msec() / 1000.0
	if visible and ((came and now - asked > 5.0) or asked < 0.0 or (is_here and now - asked > (12.0 if failed else 60.0) and not host.busy and host.mode != "panel")): _ask()

func _process(dt: float) -> void:
	if not visible or host.busy: return
	var p := to_local(host.walker.global_position); var t := Time.get_ticks_msec() / 1000.0
	for id: String in chests:
		var c: Dictionary = chests[id]; var near: bool = is_open and (c.node as Node3D).position.distance_to(p) < (3.7 if c.at > 2.0 else 2.2); c.open = move_toward(c.open, 1.0 if near else 0.0, dt * 2.5)
		if c.lid: (c.lid as Node3D).rotation.x = -1.25 * smoothstep(0.0, 1.0, c.open)
		var i: Node3D = c.isle; i.rotation.y += dt * (0.25 + 0.5 * c.open); i.position.y = c.at + 0.03 * sin(t * 1.3 + i.position.z * 3.0 + c.at * 90.0) + 0.1 * c.open
