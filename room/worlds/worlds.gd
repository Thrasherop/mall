extends Node3D
## Block by Block: a storeroom with a chest for every Minecraft world the worlds service offers.
## One of them can have a golden chest of its own at the far end (public/worlds.json).
## The list is asked for when someone comes in. Opening a chest hands over to the page (site/worlds/shop.js).

const Build := preload("res://kit/build.gd")
const Batch := preload("res://shops/batch.gd")
const Shell := preload("res://shops/blocks_shell.gd")
const M := "res://worlds/models/"      # only what belongs to a special world
const PAGE := 6                       # chests there is a place for, besides the golden one
const HALF := 3.4
const TINT := {"stone_a": "6e6f78", "stone_b": "5c5d66", "plank_a": "a9793f", "plank_b": "946733", "earth": "7a5333", "grass": "5fa043", "sand": "dcc98f", "end": "e3e0a3", "glow_a": "ffd9a0", "glow_b": "7fe0ff", "glow_c": "ffc861", "dark": "1b1a2b", "terracotta": "8a2f2a", "plum": "3a2350",
	"gold_a": "d79a1e", "gold_b": "ffd24a", "stone_dark": "2a2a36", "stone_mid": "3c3c4b", "shoe_white": "f4f2ec", "shoe_black": "15151a", "shoe_sole": "e9e1cf", "shoe_lace": "ffffff", "shoe_lining": "2b2b33", "shoe_gold": "d9a520",
	"chest_rim": "321c14", "chest_grain": "99551e", "chest_oak": "c17a2d", "chest_honey": "db953b", "chest_light": "f0b452", "chest_iron": "d8e0e4", "chest_steel": "596271",
	"gold_rim": "512906", "gold_edge": "875010", "gold_ochre": "b4740d", "gold_light": "ffea84", "gold_clasp": "ffe890", "gold_flash": "fffde2", "gold_shade": "ab6915"}

var host: Node3D
var data := {}
var body: Node3D                     # everything that depends on which worlds there are
var shop: Node3D
var field: Node3D                    # the landscape next door
var shell: RefCounted
var page := 0                        # more than six: the front desk shows the next ones
var chests := {}                     # id -> {lid, isle, open}
var worlds: Array = []
var is_open := true
var asked := -INF
var failed := false
var here_now := false
var said := ""
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func inside(p: Vector3) -> bool: return p.y > -1.0 and p.y < 5.0 and (absf(p.x) < HALF + 0.3 and p.z < 0.0 and p.z > -18.3 or _next_door(p))
func _next_door(p: Vector3) -> bool: var q := field.transform.affine_inverse() * p; return q.z < 0.0 and q.z > -21.0 and absf(q.x) < 4.0 - q.z * 0.18
func mood() -> Dictionary: return {"sky": Color.html("1b1a2b"), "ambient": Color.html("ffe3bd"), "energy": 0.72, "sun": 0.3, "fill": 0.2, "fog": Color.html("241a14"), "fog_density": 0.008}

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Worlds"; shop = Node3D.new(); add_child(shop); field = Node3D.new(); add_child(field); var m: Node3D = h.hall; field.transform = global_transform.affine_inverse() * (m.frame(m.tile(int(m.P.worlds.landscape_tile))) as Transform3D); shell = Shell.new(); shell.build(m, shop, field)
	var desk := Node3D.new(); add_child(desk); desk.position = Vector3(-2.35, 0, -4.1); desk.rotation.y = PI / 2
	host.add_target({"id": "worlds:desk", "node": desk, "at": Vector3(0, 1.1, 0.2), "reach": 2.6, "title": "Front desk", "text": "A world is only for people who played on it, so the shop asks your player name once.", "verb": "change my player name", "act": func() -> void: host.sound("ding", desk); if host.js: host.js.worldName()})
	var board := Node3D.new(); add_child(board); board.position = Vector3(2.61, 1.35, -2.0); board.rotation.y = -PI / 2; _notice(board)
	host.add_target({"id": "worlds:help", "node": board, "at": Vector3(0, 0, 0.05), "reach": 2.6, "title": "How to open a world at home", "text": "", "verb": "read", "act": func() -> void: if host.js: host.js.worldHelp()}); _raise([])

func _put(n: String, p: Vector3, turn := 0.0, on: Node3D = body) -> Node3D: var m := Build.piece(M + n + ".glb", TINT, Vector3(0.4, 0.4, 0.4)); m.position = p; m.rotation.y = turn; on.add_child(m); return m
## A model of the shop's own kit, in its own finish.
func _kit(n: String, p: Vector3, on: Node3D, only := "") -> Node3D:
	var m: Node3D = (load(Shell.DIR + n + ".glb") as PackedScene).instantiate(); on.add_child(m); m.position = p; var all: Array = m.find_children("*", "MeshInstance3D", true, false); if m is MeshInstance3D: all.append(m)
	for x: MeshInstance3D in all: x.material_override = shell.paint("field"); if only != "": x.visible = x.name == only
	return m
func _sign(on: Node3D, spot: String, t: String, w: float, h: float, c: String) -> void: var at := on.find_child(spot, true, false) as Node3D; if at: var l := Build.label(t, plain, w, h, Color.html(c), 1.0); l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, 0, 0.012)); on.add_child(l)

## Puts out a chest per world: six at a time, left and right in turn, and the special one at the far end.
func _raise(list: Array) -> void:
	if body: host.targets = host.targets.filter(func(t: Dictionary) -> bool: return not body.is_ancestor_of(t.node)); body.queue_free()
	worlds = list; chests = {}; var prize: Variant = null; var how := {}
	for x: Dictionary in data.get("special", []): for w: Dictionary in list: if str(w.id) == str(x.id): prize = w; how = x
	if prize != null: list = list.filter(func(w: Dictionary) -> bool: return w != prize)
	body = Node3D.new(); add_child(body); var pages := maxi(1, ceili(list.size() / float(PAGE))); page = page % pages
	for i in range(page * PAGE, mini(list.size(), page * PAGE + PAGE)): _chest(list[i], i % PAGE)
	if prize != null: _prize(prize, str(how.model))
	if pages > 1: var n := Node3D.new(); body.add_child(n); n.position = Vector3(-2.35, 0, -5.9); n.rotation.y = PI / 2; host.add_target({"id": "worlds:more", "node": n, "at": Vector3(0, 1.3, 0.1), "reach": 2.4, "title": "%d worlds" % list.size(), "text": "You see %d to %d." % [page * PAGE + 1, mini(list.size(), page * PAGE + PAGE)], "verb": "show the next ones", "act": func() -> void: page += 1; host.sound("clunk", n); _raise(worlds)})

func _notice(b: Node3D) -> void:
	var l := Label3D.new(); l.text = "TAKING A WORLD HOME\n\n1. Open a chest and give your player name.\n2. Unzip what you get.\n3. Put the folder into Minecraft's \"saves\" folder.\n\nYour items come with you."; l.font_size = 48; l.pixel_size = 0.0011; l.outline_size = 0; l.width = 980; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.modulate = Color.html("fff1c4"); l.double_sided = false; b.add_child(l)

func _size(n: float) -> String: return "%.1f GB" % (n / 1e9) if n >= 1e9 else "%d MB" % maxi(1, roundi(n / 1e6))

## The one that means most: a golden chest on a podium at the end of the hall, and above it something from that world, slowly turning.
func _prize(w: Dictionary, model: String) -> void:
	var n := Node3D.new(); n.position = Vector3(0, 0, -17.14); body.add_child(n); var foot := _kit("pedestal", Vector3.ZERO, n); foot.scale = Vector3(1.16, 1.25, 1.11); var name_ := str(w.name); var cut := name_.find(" (")
	for t: Array in ([[name_, 0.16, 0.0]] if cut < 0 else [[name_.left(cut), 0.13, 0.05], [name_.substr(cut + 1), 0.06, -0.075]]): var l := Build.label(t[0], plain, 1.1, t[1], Color.html("ffe08a"), 1.1); l.position = Vector3(0, 0.33 + t[2], 0.902); n.add_child(l)
	Build.solid(n, Vector3(0, 0.71, 0.45), Vector3(1.35, 1.42, 1.0)); var c := _kit("gold", Vector3(0, 0.625, 0.07), n)
	var thing := _put(model, Vector3(0, 2.06, 0.5), 0.6, n); _gild(thing); chests[str(w.id)] = {"lid": c.find_child("lid", true, false), "isle": thing, "node": n, "open": 0.0, "at": 2.06}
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
	var s := -1.0 if i % 2 == 0 else 1.0; var n := Node3D.new(); n.position = Vector3(s * 3.12, 0, -7.35 - floorf(i / 2.0) * 1.9); n.rotation.y = -s * PI / 2; body.add_child(n)
	_kit("pedestal", Vector3.ZERO, n); var l := Build.label(str(w.name).left(28), plain, 0.88, 0.12, Color.html("fff1c4"), 1.0); l.position = Vector3(0, 0.26, 0.812); n.add_child(l); var c := _kit("chest", Vector3(0, 0.5, 0.09), n); Build.solid(n, Vector3(0, 0.6, 0.4), Vector3(1.15, 1.2, 0.85))
	var isle := _kit("isles", Vector3(0, 1.62, 0.4), n, "isle%d" % (hash(str(w.id)) % 3)); isle.rotation.y = i * 1.3; isle.scale = Vector3.ONE * 1.25; chests[str(w.id)] = {"lid": c.find_child("lid", true, false), "isle": isle, "node": n, "open": 0.0, "at": 1.62 + 0.04 * (i % 3)}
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
		if list != worlds or is_open != was or said != before: _raise(list)
		if here_now: _tell())
	r.request(host.js.absolute(str(data.get("base", "../worlds/")) + "list"))

## The line under the prompts, for as long as you are in here.
func _tell() -> void: host.note = said if not is_open else "" if not worlds.is_empty() or asked < 0.0 else "No worlds here yet."; host.say()

func watch(p: Vector3, is_here: bool) -> void:
	var q := field.transform.affine_inverse() * p; visible = is_here or (p.z > -0.5 or q.z > -0.5) and absf(p.y) < 9.0; var came := is_here and not here_now; if here_now and not is_here: host.note = ""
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
