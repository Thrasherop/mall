extends Node3D
## The public gallery: a hall with a room for each room name in public/gallery.json, and one for each exhibit.
## Rooms and hanging places are worked out from the list, always the same way, so changing a picture never needs changes here.
## An exhibit's own pictures and words are fetched only while it is open. The server refuses them when it is closed.

const Build := preload("res://kit/build.gd")
const M := "res://gallery/models/"
const HALL := 3.6                    # half the hall's width
const DEEP := 7.4                    # of the side rooms, away from the hall
const HIGH := 3.9
const PORCH := Vector2(0.6, 3.6)     # just inside, the ceiling is lower for this far and this high: higher, and one sees its roof over the shopfront
const SKYLIGHT := 1.6                # and where the skylight begins, for the same reason
const WAY := 2.806                   # height of the doorway from the mall: a ground-floor front, and 6 mm
const T := 0.3                       # walls
const DOOR := Vector2(2.4, 2.8)
const HANG := 1.62                   # height of a picture's middle
const EXHIBIT := 13.0                # length kept free for one exhibit
const TINT := {"main": "3a2a4d", "accent": "c9a06a", "glow_a": "fff1d6", "glow_b": "bfe0ff", "glow_c": "ffd27a", "oak": "c9a06a", "walnut": "5a3a26"}
const WALLS: Array[String] = ["1d2842", "2f4a40", "5a4a3c", "5c2f3a", "39335c", "2f4f5c"]      # one colour per room, in order
const AGAIN := 20.0                  # seconds before asking again whether an exhibit is open

class Hall:                          # one side room
	var name := ""; var x := 0.0; var before := ""; var after := ""; var z0 := 0.0; var z1 := 0.0; var side := 1.0; var node: Node3D; var tint := ""; var arch := Vector3.ZERO
class Pic:
	var info: Dictionary; var mat: StandardMaterial3D; var node: Node3D; var small: Texture2D; var asked := 0; var base := ""; var room: Hall

var host: Node3D
var data := {}
var halls: Array[Hall] = []
var pics: Array[Pic] = []
var shows := {}                      # exhibit id -> {hall, gate, sign, open, asked, node}
var end := -20.0
var here_now := false
var window: StandardMaterial3D        # the skylight: what one sees through it is the time of day in Utah
var _lit := -INF
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")
var serif: Font = preload("res://gallery/fonts/CinzelDecorative-Bold.ttf")

func inside(p: Vector3) -> bool: return p.z < 0.2 and p.z > end - 14.0 and absf(p.x) < HALL + DEEP + 1.0 and p.y > -1.0 and p.y < HIGH + 1.0
func mood() -> Dictionary: return {"sky": Color.html("e8ecf2"), "ambient": Color.html("fff6ea"), "energy": 0.86, "sun": 0.35, "fill": 0.3}

func _put(n: String, p: Vector3, turn := 0.0, on: Node3D = self, tint := TINT) -> Node3D: var m := Build.piece(M + n + ".glb", tint, Vector3(0.3, 0.3, 0.3)); m.position = p; m.rotation.y = turn; on.add_child(m); return m
func _sign(on: Node3D, spot: String, t: String, w: float, h: float, c: String, f: Font = plain) -> Label3D:
	var at := on.find_child(spot, true, false) as Node3D; if at == null: return null
	var l := Build.label(t, f, w, h, Color.html(c), 1.05); l.transform = at.transform.orthonormalized(); l.translate_object_local(Vector3(0, 0, 0.012)); on.add_child(l); return l

func build(h: Node3D, d: Dictionary) -> void:
	host = h; data = d; name = "Gallery"; set_meta("joins", Vector3(40, 40, 40)); var names: Array[String] = []; var by := {}
	for p: Dictionary in d.get("pictures", []):
		if not by.has(p.room): by[p.room] = []; names.append(p.room)
		by[p.room].append(p)
	# rooms go left and right in turn, each just long enough for its pictures
	var z := {-1.0: -2.2, 1.0: -2.2}
	for i in names.size():
		var side := -1.0 if z[-1.0] >= z[1.0] else 1.0; var a := Hall.new(); a.name = names[i]; a.side = side; a.tint = WALLS[i % WALLS.size()]; a.z0 = z[side]; a.z1 = a.z0 - _length(by[names[i]]); z[side] = a.z1 - T; halls.append(a)
	for id: String in d.get("exhibits", []):
		var side := -1.0 if z[-1.0] >= z[1.0] else 1.0; var a := Hall.new(); a.side = side; a.tint = "17132b"; a.z0 = z[side]; a.z1 = a.z0 - EXHIBIT; z[side] = a.z1 - T; halls.append(a); shows[id] = {"hall": a, "open": false, "asked": -INF, "waiting": false}
	for a in halls:                  # neighbours share a wall, with each one's own colour on its side
		for b in halls: if b.side == a.side and is_equal_approx(b.z0, a.z1 - T): a.after = b.tint; b.before = a.tint
	end = minf(minf(z[-1.0], z[1.0]), -14.0) - 1.6
	for a in halls: _room(a)
	_atrium()
	for a in halls: if by.has(a.name): _hang(a, by[a.name], a.node, "", "pic:")
	for id: String in shows: _gate(id)

# ---------------------------------------------------------------- sizes and hanging

## How big a picture hangs: by its area, so wide and tall ones feel equally big. Small originals stay small.
func _size(p: Dictionary) -> Vector2:
	var w := float(p.get("width", 4)); var h := float(p.get("height", 3)); var r := w / h; var area := 1.75 if maxf(w, h) > 1400 else 0.85; var s := Vector2(sqrt(area * r), sqrt(area / r)); return s * minf(1.0, minf(2.5 / s.x, 1.75 / s.y))

func _length(list: Array) -> float:
	var need := 0.0
	for p: Dictionary in list: need += _size(p).x + (1.0 if _size(p).x > 1.5 else 1.3)
	return clampf(need - (DEEP - 1.4) * 2.0 + 1.6, 5.6, 16.0)

## Pictures go around the room in order: side wall, back wall, side wall, each wall's evenly spread.
func _hang(a: Hall, list: Array, on: Node3D, base: String, prefix: String) -> void:
	var out := HALL + T + DEEP; var walls: Array = [[Vector3(a.side * (HALL + T + 0.9), 0, a.z0), Vector3(a.side, 0, 0), DEEP - 1.3, Vector3(0, 0, -1)], [Vector3(a.side * out, 0, a.z0 - 0.5), Vector3(0, 0, -1), a.z0 - a.z1 - 1.0, Vector3(-a.side, 0, 0)], [Vector3(a.side * (out - 0.4), 0, a.z1), Vector3(-a.side, 0, 0), DEEP - 1.3, Vector3(0, 0, 1)]]
	var total := 0.0; var room := 0.0
	for p: Dictionary in list: total += _size(p).x + 0.9
	for w: Array in walls: room += w[2]
	var i := 0
	for n in walls.size():
		var w: Array = walls[n]; var row: Array = []; var used := 0.0; var fair := total * float(w[2]) / room
		while i < list.size():
			var add := _size(list[i]).x + 0.9
			if not row.is_empty() and (used + add > w[2] + 0.4 or (n < walls.size() - 1 and used + add * 0.5 > fair)): break
			row.append(list[i]); used += add; i += 1
		var gap: float = (w[2] - used + 0.9 * row.size()) / maxf(row.size(), 1.0); var x := gap * 0.5
		for p: Dictionary in row: var s := _size(p); _picture(a, p, s, (w[0] as Vector3) + (w[1] as Vector3) * (x + s.x * 0.5), w[3], on, base, prefix); x += s.x + gap

func _picture(a: Hall, p: Dictionary, s: Vector2, at: Vector3, out: Vector3, on: Node3D, base: String, prefix: String) -> void:
	var n := Node3D.new(); n.position = at + out * 0.02 + Vector3(0, HANG, 0); n.rotation.y = atan2(out.x, out.z); on.add_child(n)
	var frame := SurfaceTool.new(); frame.begin(Mesh.PRIMITIVE_TRIANGLES); var wide := 0.055 if prefix == "pic:" else 0.03
	for b: Array in [[Vector3(0, s.y * 0.5 + wide * 0.5, 0.03), Vector3(s.x + wide * 2, wide, 0.06)], [Vector3(0, -s.y * 0.5 - wide * 0.5, 0.03), Vector3(s.x + wide * 2, wide, 0.06)], [Vector3(-s.x * 0.5 - wide * 0.5, 0, 0.03), Vector3(wide, s.y, 0.06)], [Vector3(s.x * 0.5 + wide * 0.5, 0, 0.03), Vector3(wide, s.y, 0.06)]]: var bm := BoxMesh.new(); bm.size = b[1]; frame.append_from(bm, 0, Transform3D(Basis.IDENTITY, b[0]))
	var fm := MeshInstance3D.new(); fm.mesh = frame.commit(); fm.material_override = Build.mat("brass" if prefix == "pic:" else "white", TINT); n.add_child(fm)
	# a pool of light on the wall, without a real lamp
	var glow := MeshInstance3D.new(); var gq := QuadMesh.new(); gq.size = Vector2(s.x + 1.5, s.y + 1.7); glow.mesh = gq; glow.position = Vector3(0, 0.12, 0.004); glow.material_override = _pool(); n.add_child(glow)
	var face := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = s; face.mesh = q; face.position.z = 0.02; var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color.html("2a2734"); mat.disable_fog = true; face.material_override = mat; n.add_child(Build.moves(face))      # its picture comes later
	if s.x > 0.8: var lamp := _put("gallery_light", Vector3(0, HIGH - HANG - 0.02, 0.95), 0.0, n); lamp.scale = Vector3(minf(s.x / 1.6, 1.2), 1, 1)
	_plaque(n, p, s, prefix)
	var pic := Pic.new(); pic.info = p; pic.mat = mat; pic.node = n; pic.base = base; pic.room = a; pics.append(pic)
	var id := prefix + str(p.id); var title := str(p.title) if p.get("title") else "Untitled"; var by := "%s, %s" % [p.artist, p.year] if p.get("artist") else ""
	host.add_target({"id": id, "node": n, "at": Vector3(0, 0, 0.05), "size": s, "reach": 5.2, "title": title, "text": by, "verb": "look closer", "act": func() -> void: if host.js: host.js.info(id)})

static var _light: StandardMaterial3D
func _pool() -> StandardMaterial3D:
	if _light: return _light
	_light = StandardMaterial3D.new(); _light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _light.disable_fog = true
	var g := Gradient.new(); g.set_color(0, Color(1.0, 0.92, 0.78, 0.30)); g.set_color(1, Color(1.0, 0.92, 0.78, 0.0)); var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.5, 1.0); t.width = 64; t.height = 64; _light.albedo_texture = t; return _light

func _text(t: String, size: float, width: float, c: String) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = 48; l.outline_size = 0; l.pixel_size = size / 48.0; l.width = width / l.pixel_size; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.double_sided = false; l.modulate = Color.html(c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; l.vertical_alignment = VERTICAL_ALIGNMENT_TOP; l.line_spacing = 2.0; return l

## The card beside a picture: title, maker, and what there is to say about it.
func _plaque(n: Node3D, p: Dictionary, s: Vector2, prefix: String) -> void:
	var words := _plain(str(p.get("about", p.get("text", "")))); var head := str(p.title) if p.get("title") else "Untitled"; if p.get("part"): head += " (%s)" % p.part
	var by := "%s, %s" % [p.artist, p.year] if p.get("artist") else str(p.get("credit", ""))
	var w := 0.78; var lines := ceili(words.length() / 38.0); var top := 0.085 + 0.058 * ceilf(head.length() / 24.0); var h := top + 0.035 + lines * 0.0385 + 0.025
	var c := Node3D.new(); c.position = Vector3(s.x * 0.5 + 0.09 + w * 0.5, -0.15, 0.008); n.add_child(c); if prefix != "pic:" or s.x > 1.5: c.position = Vector3(s.x * 0.5 - w * 0.5, -s.y * 0.5 - 0.1 - h * 0.5, 0.008)
	c.add_child(Build.box(Vector3.ZERO, Vector3(w, h, 0.012), "white", TINT)); var y := h * 0.5 - 0.022
	for part: Array in [[head, 0.043, "2d2438", top - 0.05], [by, 0.027, "8a5a1f", 0.046], [words, 0.0275, "4a4157", 0.0]]: var l := _text(part[0], part[1], w - 0.05, part[2]); l.position = Vector3(-w * 0.5 + 0.025, y, 0.008); l.offset = Vector2(0, 0); c.add_child(l); y -= part[3]

## Without the little pictures (emoji) that the room's fonts don't have. The page shows the text as it was written.
func _plain(t: String) -> String:
	var out := ""
	for ch in t: if ch.unicode_at(0) < 0x2190: out += ch
	return out.strip_edges()

# ---------------------------------------------------------------- walls

func _wall(on: Node3D, a: Vector3, b: Vector3, tint: String, holes: Array = [], both := "", high := HIGH) -> void:
	var along := (b - a).normalized(); var long := a.distance_to(b); var x := 0.0; var parts: Array = []
	for o: float in holes: var g := DOOR.x * 0.5 + 0.1; parts.append([x, o - g, 0.0, high]); parts.append([o - g, o + g, DOOR.y + 0.1, high]); x = o + g
	parts.append([x, long, 0.0, high]); var turn := atan2(-along.z, along.x); var side := along.cross(Vector3.UP)
	for p: Array in parts:
		var w: float = p[1] - p[0]; if w < 0.02: continue
		var at: Vector3 = a + along * ((p[0] + p[1]) * 0.5) + Vector3(0, (p[2] + p[3]) * 0.5, 0); var size := Vector3(w, p[3] - p[2], T)
		Build.solid(on, at, size, Vector3(0, turn, 0))
		for f: Array in [[-1.0, tint], [1.0, both if both != "" else tint]]:
			var m := Build.box(at + side * f[0] * T * 0.25, Vector3(w, size.y, T * 0.5), "wall", {"wall": f[1]}); m.rotation.y = turn; on.add_child(m)
			if p[2] == 0.0: var k := Build.box(at + side * f[0] * (T * 0.5 + 0.012) + Vector3(0, 0.07 - size.y * 0.5, 0), Vector3(w, 0.14, 0.024), "accent", TINT); k.rotation.y = turn; on.add_child(k)

func _plane(on: Node3D, x0: float, x1: float, z0: float, z1: float, y: float, m: Material, up := true) -> void:
	var n := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(absf(x1 - x0), absf(z1 - z0)); n.mesh = pm; n.position = Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5); if not up: n.rotation.x = PI
	n.material_override = m; on.add_child(n)

func _boards() -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = preload("res://gallery/shaders/boards.gdshader"); return m

func _room(a: Hall) -> void:
	a.node = Node3D.new(); a.node.name = "Room"; a.node.set_meta("joins", Vector3(40, 40, 40)); add_child(a.node); var x0 := a.side * (HALL + T); var x1 := a.side * (HALL + T + DEEP); var h := a.side * T * 0.5; a.arch = Vector3(a.side * (HALL + T * 0.5), 0, (a.z0 + a.z1) * 0.5)
	var lo := minf(x0, x1 + h * 2); var hi := maxf(x0, x1 + h * 2); _wall(a.node, Vector3(x1 + h, 0, a.z0), Vector3(x1 + h, 0, a.z1), a.tint)
	if a.before == "": _wall(self, Vector3(lo, 0, a.z0 + T * 0.5), Vector3(hi, 0, a.z0 + T * 0.5), a.tint)
	_wall(self, Vector3(lo, 0, a.z1 - T * 0.5), Vector3(hi, 0, a.z1 - T * 0.5), a.after if a.after != "" else a.tint, [], a.tint)
	var g := DOOR.x * 0.5 + 0.22; for q: Array in [[a.z0, a.arch.z + g, 0.0], [a.arch.z - g, a.z1, 0.0], [a.arch.z + g, a.arch.z - g, DOOR.y + 0.48]]: a.node.add_child(Build.box(Vector3(x0 + a.side * 0.006, (HIGH + q[2]) * 0.5, (q[0] + q[1]) * 0.5), Vector3(0.012, HIGH - q[2], absf(q[0] - q[1])), "wall", {"wall": a.tint}))      # its own colour beside the way in too
	_plane(a.node, x0, x1, a.z0, a.z1, 0.0, _boards()); _plane(a.node, x0, x1, a.z0, a.z1, HIGH, Build.mat("ceil", {"ceil": "d9d4cc" if a.name != "" else "14101f"}), false)
	var mid := Vector3((x0 + x1) * 0.5, 0, (a.z0 + a.z1) * 0.5); Build.solid(self, mid + Vector3(0, -0.25, 0), Vector3(DEEP + 1.0, 0.5, a.z0 - a.z1 + 0.6)); Build.solid(self, mid + Vector3(0, HIGH + 0.25, 0), Vector3(DEEP + 1.0, 0.5, a.z0 - a.z1 + 0.6))
	if a.name != "": _bench(a, mid)

func _bench(a: Hall, mid: Vector3) -> void: host.add_seat(_put("gallery_bench", mid, PI / 2, a.node), [Vector3(-0.45, 0.45, 0), Vector3(0.45, 0.45, 0)], {"both_sides": true, "tilt": 0.02}); Build.solid(a.node, mid + Vector3(0, 0.22, 0), Vector3(0.5, 0.45, 1.8)); Build.shade(a.node, mid, Vector2(0.8, 2.1), 0.4)

func _atrium() -> void:
	for s: float in [-1.0, 1.0]:
		var holes: Array = []; var x := s * (HALL + T * 0.5)
		for a in halls: if a.side == s: holes.append(-a.arch.z - PORCH.x)
		_wall(self, Vector3(x, 0, 0), Vector3(x, 0, -PORCH.x), "f3eee4", [], "", PORCH.y); _wall(self, Vector3(x, 0, -PORCH.x), Vector3(x, 0, end), "f3eee4", holes)
		for a in halls:
			if a.side != s: continue
			var arch := _put("gallery_arch", a.arch, -s * PI / 2)
			if a.name != "": _sign(arch, "sign", a.name, 1.75, 0.17, "ffe2a8"); _sign(arch, "sign_back", "Back to the hall", 1.75, 0.14, "ffe2a8")
			else: shows[shows.keys()[_nth(a)]].arch = arch
	for s: float in [-1.0, 1.0]: _wall(self, Vector3(s * 1.106, 0, -T * 0.5), Vector3(s * (HALL + T), 0, -T * 0.5), "f3eee4", [], "", PORCH.y)      # 6 mm behind the sides of the way in, or their ends lie in one plane
	var over := Vector3(2.4, PORCH.y - WAY, T); add_child(Build.box(Vector3(0, WAY + over.y * 0.5, -T * 0.5), over, "wall", {"wall": "f3eee4"})); Build.solid(self, Vector3(0, WAY + over.y * 0.5, -T * 0.5), over)
	_wall(self, Vector3(-HALL - T, 0, end - T * 0.5), Vector3(HALL + T, 0, end - T * 0.5), "f3eee4")
	_plane(self, -HALL - T, HALL + T, 0.0, end, 0.0, _boards()); Build.solid(self, Vector3(0, -0.25, end * 0.5), Vector3(HALL * 2 + 1, 0.5, -end + 0.6)); Build.solid(self, Vector3(0, HIGH + 0.25, end * 0.5), Vector3(HALL * 2 + 1, 0.5, -end))
	# a long skylight down the middle
	var ceil := Build.mat("ceil", {"ceil": "efe9de"}); _plane(self, -HALL - T, HALL + T, 0.0, -PORCH.x, PORCH.y, ceil, false); add_child(Build.box(Vector3(0, (PORCH.y + HIGH) * 0.5, -PORCH.x + 0.01), Vector3((HALL + T) * 2, HIGH - PORCH.y, 0.02), "ceil", {"ceil": "efe9de"}))
	for s: float in [-1.0, 1.0]: _plane(self, s * 1.3, s * (HALL + T), -PORCH.x, end, HIGH, ceil, false)
	_plane(self, -1.3, 1.3, -PORCH.x, -SKYLIGHT, HIGH, ceil, false); window = (Build.mat("glow_b", {"glow_b": "d5e8fb"}) as StandardMaterial3D).duplicate(); _plane(self, -1.3, 1.3, -SKYLIGHT, end, HIGH + 0.35, window, false); Build.moves(get_child(-1))
	for s: float in [-1.0, 1.0]: add_child(Build.box(Vector3(s * 1.3, HIGH + 0.15, (end - SKYLIGHT) * 0.5), Vector3(0.08, 0.42, -end - SKYLIGHT - 0.02), "white", TINT))
	for e: Array in [[-SKYLIGHT, -0.02], [end, 0.02]]: add_child(Build.box(Vector3(0, HIGH + 0.18, e[0] + e[1]), Vector3(2.7, 0.4, 0.1), "white", TINT))
	# a plum dado with a brass line, so the long hall isn't one white wall
	for s: float in [-1.0, 1.0]:
		var from := 0.0; var stops: Array = halls.filter(func(a: Hall) -> bool: return a.side == s).map(func(a: Hall) -> float: return a.arch.z); stops.append(end - 1.45)
		for q: float in stops: var a0 := from; var a1 := q + 1.44; from = q - 1.44; if a0 - a1 > 0.1: add_child(Build.box(Vector3(s * (HALL - 0.01), 0.5475, (a0 + a1) * 0.5), Vector3(0.05, 0.855, a0 - a1), "plum", TINT)); add_child(Build.box(Vector3(s * (HALL - 0.02), 1.0, (a0 + a1) * 0.5), Vector3(0.07, 0.05, a0 - a1), "brass", TINT))
	for s: float in [-1.0, 1.0]: add_child(Build.box(Vector3(s * (1.45 + (HALL - 1.45) * 0.5), 0.5475, end + 0.01), Vector3(HALL - 1.45, 0.855, 0.05), "plum", TINT)); add_child(Build.box(Vector3(s * (1.45 + (HALL - 1.45) * 0.5), 1.0, end + 0.02), Vector3(HALL - 1.45, 0.05, 0.07), "brass", TINT))
	var z := -1.0 - SKYLIGHT
	while z > end: add_child(Build.box(Vector3(0, HIGH + 0.2, z), Vector3(2.6, 0.16, 0.07), "accent", TINT)); z -= 1.8
	var desk := _put("gallery_desk", Vector3(-2.3, 0, -1.35), PI / 2 - 0.3); _sign(desk, "sign", "Welcome", 1.5, 0.2, "ffe2a8", serif); Build.solid(self, Vector3(-2.3, 0.55, -1.35), Vector3(0.95, 1.1, 2.4), Vector3(0, -0.3, 0)); Build.shade(self, Vector3(-2.3, 0, -1.35), Vector2(1.3, 2.6), 0.4)
	var names: PackedStringArray = []; for a in halls: if a.name != "": names.append("%s, on the %s" % [a.name, "left" if a.side < 0 else "right"])
	host.add_target({"id": "gallery:desk", "node": desk, "at": Vector3(0, 1.1, 0.2), "reach": 2.6, "title": str(data.get("title", "The Gallery")), "text": "Come in, it's free. " + "; ".join(names) + ".", "verb": "ring the bell", "act": func() -> void: host.sound("ding", desk)})
	z = -7.0
	while z > end + 3.0: _bench_hall(z); z -= 6.5
	for s: float in [-1.0, 1.0]: _plant(Vector3(s * 2.9, 0, end + 0.8)); _plant(Vector3(2.9, 0, -0.9))
	var m: Dictionary = data.get("members", {}); var w := _put("members_door", Vector3(0, 0, end)); _sign(w, "sign", str(m.get("name", "Private galleries")), 1.75, 0.18, "ffe2a8"); Build.solid(self, Vector3(0, 1.5, end + 0.1), Vector3(2.6, 3.0, 0.3))
	var open: bool = str(m.get("url", "")) != "" and not m.get("soon", true)
	host.add_target({"id": "members:gallery", "node": w, "at": Vector3(0, 1.6, 0.3), "reach": 3.4, "title": str(m.get("name", "Private galleries")), "text": str(m.get("about", "")) + ("\nThis leaves the mall and opens %s, where you sign in." % m.host if open else "\nOpening soon."), "verb": "sign in" if open else "", "act": func() -> void: if open and host.js: host.js.go("gallery")})

func _nth(a: Hall) -> int: return halls.filter(func(b: Hall) -> bool: return b.name == "").find(a)
func _bench_hall(z: float) -> void: host.add_seat(_put("gallery_bench", Vector3(0, 0, z), PI / 2), [Vector3(-0.45, 0.45, 0), Vector3(0.45, 0.45, 0)], {"both_sides": true, "tilt": 0.02}); Build.solid(self, Vector3(0, 0.22, z), Vector3(0.5, 0.45, 1.8)); Build.shade(self, Vector3(0, 0, z), Vector2(0.8, 2.1), 0.4)
func _plant(p: Vector3) -> void: _put("gallery_plant", p, p.z); Build.post(self, p, 0.42, 1.2); Build.shade(self, p, Vector2(1, 1), 0.4)

# ---------------------------------------------------------------- exhibits: open or closed

func _gate(id: String) -> void:
	var s: Dictionary = shows[id]; var a: Hall = s.hall; var gate := _put("gallery_gate", a.arch, -a.side * PI / 2); _sign(gate, "sign", "Closed", 1.0, 0.24, "5c2f3a"); Build.solid(gate, Vector3(0, 1.4, 0), Vector3(DOOR.x, DOOR.y, 0.2)); Build.moves(gate); s.gate = gate; s.node = null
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
	s.open = true; var a: Hall = s.hall; var n := Node3D.new(); Build.moves(n); a.node.add_child(n); s.node = n; var base := str(data.get("exhibits_at", "../exhibits/")) + id + "/"
	if host.js: host.js.learn(JSON.stringify(_stations(id, d)), host.js.absolute(base))
	for p: Dictionary in d.pictures: p.credit = str(d.artist)
	_hang(a, d.pictures, n, base, "show:%s:" % id)
	s.signs = [_sign(s.arch, "sign", str(d.title), 1.8, 0.13, "ffe2a8"), _sign(s.arch, "sign_back", "Back to the hall", 1.75, 0.14, "ffe2a8")]
	# the maker's own words, just inside; the whole text is one key away
	var at := Vector3(a.side * (HALL + T + 1.15), 0, a.arch.z - 1.95); var st := _put("text_stand", at, a.side * -PI / 2 + a.side * 0.5, n); Build.solid(n, at + Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 1.1)); var spot := st.find_child("face", true, false) as Node3D
	var board := Node3D.new(); st.add_child(board); board.transform = spot.transform.orthonormalized() if spot else Transform3D(Basis.IDENTITY, Vector3(0, 1.45, 0.05)); board.translate_object_local(Vector3(0, 0, 0.012))
	var y := 0.7
	for part: Array in [[str(d.title), 0.056, "ffe2a8", 0.075 * ceilf(str(d.title).length() / 32.0) + 0.02], [str(d.credit), 0.024, "e8c27a", 0.06], [_plain(str(d.text)).replace("\n\n", "\n"), 0.0215, "f6ead7", 0.0]]: var l := _text(part[0], part[1], 1.0, part[2]); l.position = Vector3(-0.5, y, 0); board.add_child(l); y -= part[3]
	host.add_target({"id": "show:%s:text" % id, "node": st, "at": Vector3(0, 1.45, 0.15), "reach": 2.6, "title": str(d.title), "text": str(d.credit), "verb": "read", "act": func() -> void: if host.js: host.js.info("show:%s:text" % id)})
	(s.gate as Node3D).visible = false; for b in (s.gate as Node3D).get_children(): if b is StaticBody3D: (b as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED

func _close(id: String) -> void:
	var s: Dictionary = shows[id]; s.open = false; var n: Node3D = s.node; var p := to_local(host.walker.global_position); var a: Hall = s.hall
	host.targets = host.targets.filter(func(t: Dictionary) -> bool: return not n.is_ancestor_of(t.node)); pics = pics.filter(func(x: Pic) -> bool: return not n.is_ancestor_of(x.node)); n.queue_free(); s.node = null
	for l: Variant in s.signs: if l: (l as Node).queue_free()
	if host.js: host.js.forget("show:%s:" % id)
	(s.gate as Node3D).visible = true; for b in (s.gate as Node3D).get_children(): if b is StaticBody3D: (b as StaticBody3D).process_mode = Node.PROCESS_MODE_INHERIT
	if here_now and p.x * a.side > HALL and p.z < a.z0 and p.z > a.z1: host.blink(func() -> void: host.walker.place(to_global(Vector3(0, 0.05, a.arch.z)), global_rotation.y))

func _stations(id: String, d: Dictionary) -> Dictionary:
	var out := {}; var link := {"label": str(d.source_label), "url": str(d.source)}
	for p: Dictionary in d.pictures: var t := str(p.title) if p.get("title") else "Untitled"; out["show:%s:%s" % [id, p.id]] = {"id": p.id, "title": t, "about": {"title": t + (" (%s)" % p.part if p.get("part") else ""), "sub": "By " + str(d.artist), "picture": str(p.id) + ".webp", "wide": true, "text": str(p.text), "notes": [str(d.credit)], "links": [link]}}
	var body: Array = Array(str(d.text).split("\n\n")); out["show:%s:text" % id] = {"id": id, "title": d.title, "about": {"title": d.title, "sub": "By " + str(d.artist), "text": body[0], "notes": body.slice(1) + [str(d.credit)], "links": [link]}}; return out

# ---------------------------------------------------------------- while walking

func watch(p: Vector3, is_here: bool) -> void:
	visible = p.z < 8.0 and absf(p.x) < 16.0 and absf(p.y) < 3.0; var came := is_here and not here_now; here_now = is_here
	if not visible: return
	var now := Time.get_ticks_msec() / 1000.0
	if window and host.js and now - _lit > 5.0 and host.js.utah != null: _lit = now; var up := float(str(host.js.utah()).get_slice(",", 3)); window.albedo_color = Color.html("26305c").lerp(Color.html("d5e8fb"), smoothstep(-7.0, 9.0, up)).lerp(Color.html("ffb58a"), smoothstep(-7.0, 0.0, up) * (1.0 - smoothstep(4.0, 18.0, up)) * 0.6)
	for id: String in shows:
		var s: Dictionary = shows[id]; var near: float = p.distance_to((s.hall as Hall).arch)
		if came or (is_here and near < 9.0 and now - s.asked > AGAIN) or s.asked < 0.0: _ask(id)
	for a in halls: a.node.visible = absf(p.z - a.arch.z) < 24.0 and p.x * a.side < HALL + 2.0 or (p.z < a.z0 and p.z > a.z1 and p.x * a.side > HALL)
	for x in pics:
		if not x.room.node.visible: continue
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
