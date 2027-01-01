extends Node3D
## The public gallery: a hall with a room for each room name in public/gallery.json, and one for each exhibit.
## The rooms are models (parts/gallery). Where each picture hangs is in hanging.json there; one that isn't in it takes the next reserved place.
## An exhibit's own pictures and words are fetched only while it is open. The server refuses them when it is closed.

const Build := preload("res://kit/build.gd")
const M := "res://gallery/models/"
const Batch := preload("res://shops/batch.gd")
const Shell := preload("res://shops/gallery_shell.gd")
const HALL := 3.6                    # half the passage's width
const T := 0.3                       # walls
const HIGH := 3.9
const DOOR := Vector2(2.4, 2.8)
const END := -40.7                   # the far wall, with the members' door
const SHOW := Vector3(-3.75, 0, -28.5)      # the way into the exhibit's room
const SHOW_Z := Vector2(-22.0, -35.0)
const HANG := 1.62                   # height of a picture's middle
const TINT := {"main": "3a2a4d", "accent": "c9a06a", "glow_a": "fff1d6", "glow_b": "bfe0ff", "glow_c": "ffd27a", "oak": "c9a06a", "walnut": "5a3a26"}
const AGAIN := 20.0                  # seconds before asking again whether an exhibit is open

class Pic:
	var info: Dictionary; var mat: StandardMaterial3D; var node: Node3D; var small: Texture2D; var asked := 0; var base := ""; var back := false

var host: Node3D
var data := {}
var pics: Array[Pic] = []
var shows := {}                      # exhibit id -> {hall, gate, sign, open, asked, node}
var front: Node3D                    # the first room and the passage
var back: Node3D                     # the four rooms beside it
var shell: RefCounted
var hang := {}                       # a picture's key -> its place
var spare: Array = []
var hour := 12.0:
	set(v): hour = v; if shell: shell.finishes.hour = v
var here_now := false
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")
var serif: Font = preload("res://gallery/fonts/CinzelDecorative-Bold.ttf")

func inside(p: Vector3) -> bool: return p.y > -1.0 and p.y < HIGH + 1.5 and (p.z < 0.0 and p.z > -21.0 and absf(p.x) < 8.0 or p.z <= -21.0 and p.z > END - 0.5 and absf(p.x) < 11.6)
func mood() -> Dictionary: return {"sky": Color.html("e8ecf2"), "ambient": Color.html("fff6ea"), "energy": 0.86, "sun": 0.35, "fill": 0.3}

func _put(n: String, p: Vector3, turn := 0.0, on: Node3D = self, tint := TINT) -> Node3D: var m := Build.piece(M + n + ".glb", tint, Vector3(0.3, 0.3, 0.3)); m.position = p; m.rotation.y = turn; on.add_child(m); return m
func _sign(on: Node3D, spot: String, t: String, w: float, h: float, c: String, f: Font = plain) -> Label3D:
	var at := on.find_child(spot, true, false) as Node3D; if at == null: return null
	var l := Build.label(t, f, w, h, Color.html(c), 1.05); l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, 0, 0.012)); on.add_child(l); return l

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Gallery"; front = Node3D.new(); back = Node3D.new(); add_child(front); add_child(back); shell = Shell.new(); shell.gallery(h.hall, front, back); Batch.forget()
	for p: Dictionary in Batch.read(Shell.DIR + "hanging.json"):
		if str(p.key).begins_with("reserve"): spare.append(p)
		else: hang[p.key] = p
	for p: Dictionary in d.get("pictures", []): _picture(p, self, "", "pic:")
	for id: String in d.get("exhibits", []): shows[id] = {"open": false, "asked": -INF, "waiting": false}; _gate(id); break      # there is one room for an exhibit
	if shows.is_empty(): _gate("")
	_inside()

## A place on the wall for a picture: its own, or the next free one, in which it is made as big as fits.
func _place(key: String, p: Dictionary) -> Dictionary:
	if hang.has(key): return hang[key]
	if spare.is_empty(): push_warning("No place left for " + key); return {}
	var q: Dictionary = spare.pop_front().duplicate(true); var r := float(p.get("width", 4)) / float(p.get("height", 3)); var s := Vector2(q.size[0], q.size[1]); s = Vector2(minf(s.x, s.y * r), minf(s.y, s.x / r)); q.size = [s.x, s.y]; q["new"] = true; hang[key] = q; return q

func _picture(p: Dictionary, on: Node3D, base: String, prefix: String) -> void:
	var id := prefix + str(p.id); var q := _place(id, p); if q.is_empty(): return
	var turn := Basis(Vector3.UP, deg_to_rad(q.yaw_degrees)); var s := Vector2(q.size[0], q.size[1]); var n := Node3D.new(); n.transform = Transform3D(turn, Vector3(q.center[0], q.center[1], q.center[2])); on.add_child(n)
	if q.has("new"):      # the models have no frame there
		for b: Array in [[Vector3(0, s.y * 0.5 + 0.025, 0), Vector3(s.x + 0.1, 0.05, 0.05)], [Vector3(0, -s.y * 0.5 - 0.025, 0), Vector3(s.x + 0.1, 0.05, 0.05)], [Vector3(-s.x * 0.5 - 0.025, 0, 0), Vector3(0.05, s.y, 0.05)], [Vector3(s.x * 0.5 + 0.025, 0, 0), Vector3(0.05, s.y, 0.05)]]: n.add_child(Build.box(b[0], b[1], "walnut", TINT))
	var face := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = s; face.mesh = m; var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color.html("d9d2c4"); mat.disable_fog = true; face.material_override = mat; n.add_child(face)      # its picture comes later
	_plaque(on, p, q, turn); var pic := Pic.new(); pic.info = p; pic.mat = mat; pic.node = n; pic.base = base; pic.back = float(q.center[2]) < -21.0 and absf(float(q.center[0])) > HALL + T; pics.append(pic)
	var title := str(p.title) if p.get("title") else "Untitled"; var by := "%s, %s" % [p.artist, p.year] if p.get("artist") else ""
	host.add_target({"id": id, "node": n, "at": Vector3(0, 0, 0.03), "size": s, "reach": 5.2, "title": title, "text": by, "verb": "look closer", "act": func() -> void: if host.js: host.js.info(id)})

func _text(t: String, size: float, width: float, c: String) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = 48; l.outline_size = 0; l.pixel_size = size / 48.0; l.width = width / l.pixel_size; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.double_sided = false; l.modulate = Color.html(c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; l.vertical_alignment = VERTICAL_ALIGNMENT_TOP; l.line_spacing = 2.0; return l

## The words on the card beside a picture: title, maker, and what there is to say about it, as large as the card allows.
func _plaque(on: Node3D, p: Dictionary, q: Dictionary, turn: Basis) -> void:
	var words := _plain(str(p.get("about", p.get("text", "")))); var head := str(p.title) if p.get("title") else "Untitled"; if p.get("part"): head += " (%s)" % p.part
	var by := "%s, %s" % [p.artist, p.year] if p.get("artist") else str(p.get("credit", "")); var w: float = q.label_size[0]; var h: float = q.label_size[1]
	var c := Node3D.new(); c.transform = Transform3D(turn, Vector3(q.label_center[0], q.label_center[1], q.label_center[2])); c.translate_object_local(Vector3(0, 0, 0.004)); on.add_child(c)
	if q.has("new"): c.add_child(Build.box(Vector3(0, 0, -0.006), Vector3(w, h, 0.008), "white", TINT))
	var k := 1.0; var rows := func(t: String, wide: float) -> float: return ceilf(maxf(t.length(), 1) / wide)
	while k > 0.55 and 0.05 + k * (0.058 * rows.call(head, 24.0 / k) + 0.04 * rows.call(by, 40.0 / k) + 0.0385 * rows.call(words, 38.0 / k)) > h: k -= 0.04
	var y := h * 0.5 - 0.022
	for part: Array in [[head, 0.043, "2d2438", 0.058 * rows.call(head, 24.0 / k)], [by, 0.027, "7a4d17", 0.04 * rows.call(by, 40.0 / k)], [words, 0.0275, "3f3748", 0.0]]: var l := _text(part[0], part[1] * k, w - 0.05, part[2]); l.position = Vector3(-w * 0.5 + 0.025, y, 0.0); c.add_child(l); y -= part[3] * k

## Without the little pictures (emoji) that the room's fonts don't have. The page shows the text as it was written.
func _plain(t: String) -> String:
	var out := ""
	for ch in t: if ch.unicode_at(0) < 0x2190: out += ch
	return out.strip_edges()

# ---------------------------------------------------------------- what stands in the rooms

func _inside() -> void:
	for o: Dictionary in Batch.read(Shell.DIR + "gallery_furniture.json"):
		if not o.has("seats"): continue
		var n := Node3D.new(); add_child(n); n.position = Vector3(o.center[0], 0, o.center[2]); n.rotation.y = o.yaw; host.add_seat(n, o.seats.map(func(s: Array) -> Vector3: return n.transform.affine_inverse() * Vector3(s[0], s[1], s[2])), {"both_sides": true, "tilt": 0.02})
	for s: float in [-1.0, 1.0]: var n := Node3D.new(); add_child(n); n.position = Vector3(s * 0.7, 0, -12.1); host.add_seat(n, [Vector3(-0.2, 0.46, 0), Vector3(0.2, 0.46, 0)], {"both_sides": true, "tilt": 0.02})
	var desk := Node3D.new(); add_child(desk); desk.position = Vector3(2.36, 0, -2.37); desk.rotation.y = -0.43; var names := []; for p: Dictionary in data.get("pictures", []): if not p.room in names: names.append(p.room)
	host.add_target({"id": "gallery:desk", "node": desk, "at": Vector3(0, 1.1, 0.2), "reach": 2.6, "title": str(data.get("title", "The Gallery")), "text": "Come in, it's free. %s." % "; ".join(names), "verb": "ring the bell", "act": func() -> void: host.sound("ding", desk)})
	var m: Dictionary = data.get("members", {}); var w := _put("members_door", Vector3(0, 0, END)); _sign(w, "sign", str(m.get("name", "Private galleries")), 1.75, 0.18, "ffe2a8"); Build.solid(self, Vector3(0, 1.5, END + 0.1), Vector3(2.6, 3.0, 0.3))
	var open: bool = str(m.get("url", "")) != "" and not m.get("soon", true)
	host.add_target({"id": "members:gallery", "node": w, "at": Vector3(0, 1.6, 0.3), "reach": 3.4, "title": str(m.get("name", "Private galleries")), "text": str(m.get("about", "")) + ("\nThis leaves the mall and opens %s, where you sign in." % m.host if open else "\nOpening soon."), "verb": "sign in" if open else "", "act": func() -> void: if open and host.js: host.js.go("gallery")})

# ---------------------------------------------------------------- exhibits: open or closed

func _gate(id: String) -> void:
	var s: Dictionary = shows.get(id, {}); shell.frames.visible = false; var gate := _put("gallery_gate", SHOW, PI / 2); _sign(gate, "sign", "Closed", 1.0, 0.24, "5c2f3a"); Build.solid(gate, Vector3(0, 1.4, 0), Vector3(DOOR.x, DOOR.y, 0.2)); Build.moves(gate); s.gate = gate; s.node = null
	var dark := Build.box(Vector3(0, DOOR.y * 0.5, -0.12), Vector3(DOOR.x, DOOR.y, 0.02), "dark", {"dark": "17132b"}); gate.add_child(dark)
	host.add_target({"id": "gate:" + id, "node": gate, "at": Vector3(0, 1.5, 0.2), "reach": 3.0, "title": "Closed", "text": "This room isn't open right now.", "verb": ""})

## Asks the server. It alone decides; this only shows what it said.
func _ask(id: String) -> void:
	var s: Dictionary = shows[id]; if s.waiting or host.js == null: return
	s.waiting = true; s.asked = Time.get_ticks_msec() / 1000.0; var r := HTTPRequest.new(); r.accept_gzip = false; r.download_chunk_size = 1 << 23; add_child(r)
	r.request_completed.connect(func(_a: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		s.waiting = false; r.queue_free()
		var d: Variant = JSON.parse_string(body.get_string_from_utf8()) if code == 200 else null
		if d is Dictionary: _open(id, d)
		elif s.open: _close(id))
	r.request(host.js.absolute(str(data.get("exhibits_at", "../exhibits/")) + id + "/exhibit.json"))

func _open(id: String, d: Dictionary) -> void:
	var s: Dictionary = shows[id]; if s.open: return
	s.open = true; var n := Node3D.new(); back.add_child(n); s.node = n; shell.frames.visible = true; var base := str(data.get("exhibits_at", "../exhibits/")) + id + "/"
	if host.js: host.js.learn(JSON.stringify(_stations(id, d)), host.js.absolute(base))
	for p: Dictionary in d.pictures: p.credit = str(d.artist); _picture(p, n, base, "show:%s:" % id)
	# the maker's own words, just inside; the whole text is one key away
	var at := Vector3(-(HALL + T + 1.15), 0, SHOW.z - 1.95); var st := _put("text_stand", at, PI / 2 - 0.5, n); Build.solid(n, at + Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 1.1)); var spot := st.find_child("face", true, false) as Node3D
	var board := Node3D.new(); st.add_child(board); board.transform = spot.transform.orthonormalized() if spot else Transform3D(Basis.IDENTITY, Vector3(0, 1.45, 0.05)); board.translate_object_local(Vector3(0, 0, 0.012))
	var y := 0.7
	for part: Array in [[str(d.title), 0.056, "ffe2a8", 0.075 * ceilf(str(d.title).length() / 32.0) + 0.02], [str(d.credit), 0.024, "e8c27a", 0.06], [_plain(str(d.text)).replace("\n\n", "\n"), 0.0215, "f6ead7", 0.0]]: var l := _text(part[0], part[1], 1.0, part[2]); l.position = Vector3(-0.5, y, 0); board.add_child(l); y -= part[3]
	host.add_target({"id": "show:%s:text" % id, "node": st, "at": Vector3(0, 1.45, 0.15), "reach": 2.6, "title": str(d.title), "text": str(d.credit), "verb": "read", "act": func() -> void: if host.js: host.js.info("show:%s:text" % id)})
	(s.gate as Node3D).visible = false; for b in (s.gate as Node3D).get_children(): if b is StaticBody3D: (b as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED

func _close(id: String) -> void:
	var s: Dictionary = shows[id]; s.open = false; var n: Node3D = s.node; var p := to_local(host.walker.global_position); shell.frames.visible = false
	host.targets = host.targets.filter(func(t: Dictionary) -> bool: return not n.is_ancestor_of(t.node)); pics = pics.filter(func(x: Pic) -> bool: return not n.is_ancestor_of(x.node)); n.queue_free(); s.node = null
	if host.js: host.js.forget("show:%s:" % id)
	(s.gate as Node3D).visible = true; for b in (s.gate as Node3D).get_children(): if b is StaticBody3D: (b as StaticBody3D).process_mode = Node.PROCESS_MODE_INHERIT
	if here_now and p.x < -HALL and p.z < SHOW_Z.x and p.z > SHOW_Z.y: host.blink(func() -> void: host.walker.place(to_global(Vector3(0, 0.05, SHOW.z)), global_rotation.y))

func _stations(id: String, d: Dictionary) -> Dictionary:
	var out := {}; var link := {"label": str(d.source_label), "url": str(d.source)}
	for p: Dictionary in d.pictures: var t := str(p.title) if p.get("title") else "Untitled"; out["show:%s:%s" % [id, p.id]] = {"id": p.id, "title": t, "about": {"title": t + (" (%s)" % p.part if p.get("part") else ""), "sub": "By " + str(d.artist), "picture": str(p.id) + ".webp", "wide": true, "text": str(p.text), "notes": [str(d.credit)], "links": [link]}}
	var body: Array = Array(str(d.text).split("\n\n")); out["show:%s:text" % id] = {"id": id, "title": d.title, "about": {"title": d.title, "sub": "By " + str(d.artist), "text": body[0], "notes": body.slice(1) + [str(d.credit)], "links": [link]}}; return out

# ---------------------------------------------------------------- while walking

func _flat(p: Vector3) -> Vector2: var q := to_global(p); return Vector2(q.x, q.z)

func watch(p: Vector3, is_here: bool) -> void:
	var s_: RefCounted = host.hall.sight; var eye: Vector3 = host.walker.cam.global_position; s_.show(self, s_.sees("gallery 1", eye)); var came := is_here and not here_now; here_now = is_here
	if not visible: return
	var now := Time.get_ticks_msec() / 1000.0
	s_.show(back, visible and s_.sees("gallery 1", eye, [[_flat(Vector3(-3.6, 0, -21)), _flat(Vector3(3.6, 0, -21))]]))      # the side rooms: only through the wide opening behind the first one
	for id: String in shows:
		var s: Dictionary = shows[id]; var near: float = p.distance_to(SHOW)
		if came or (is_here and near < 9.0 and now - s.asked > AGAIN) or s.asked < 0.0: _ask(id)
	for x in pics:
		if x.back and not back.visible: continue
		var d := x.node.position.distance_to(p)
		if x.asked == 0 and d < 15.0: x.asked = 1; _load(x, "-small.webp")
		elif x.asked == 1 and d < 3.6 and x.small: x.asked = 2; _load(x, ".webp")
		elif x.asked == 2 and d > 8.0: x.asked = 1; x.mat.albedo_texture = x.small      # let the big one go again

func _load(x: Pic, kind: String) -> void:
	if host.js == null: return
	var base := x.base if x.base != "" else str(data.get("base", "../gallery/")) + "pictures/"
	Build.picture(self, host.js.absolute(base + str(x.info.id) + kind), func(t: Texture2D) -> void:
		if kind == "-small.webp": x.small = t
		if kind == "-small.webp" or x.asked == 2: x.mat.albedo_texture = t; x.mat.albedo_color = Color(0.97, 0.97, 0.97))
