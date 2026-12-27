extends Node3D
## One shop unit. It faces +Z; the door is in the middle. What happens at the door:
##   room      another room of the mall is behind it: walk through (it opens when that room has arrived)
##   away      a different website: walking in leaves the mall
##   soon      closed with a grille          empty   nobody has moved in yet

const Build := preload("res://kit/build.gd")
const M := "res://mall/models/"
const LOW := {"neon": "front_arcade", "space": "front_space", "books": "front_books", "plain": "front_plain"}
const HIGH := {"blocks": "upper_blocks", "gallery": "upper_gallery", "plain": "upper_plain"}
const GLOW := {"neon": {"glow_a": "ff4fd8", "glow_b": "36e2ec"}, "space": {"glow_a": "ffd27a", "glow_b": "7fb6ff"}, "blocks": {"glow_a": "ffc861"}, "gallery": {"glow_a": "fff1d6"}}
const FONTS := {"neon": preload("res://mall/fonts/Monoton-Regular.ttf"), "space": preload("res://mall/fonts/Audiowide-Regular.ttf"), "books": preload("res://mall/fonts/CinzelDecorative-Bold.ttf"), "gallery": preload("res://mall/fonts/CinzelDecorative-Bold.ttf")}

var host: Node3D
var shop := {}
var kind := "empty"
var upper := false
var deep := 3.0                      # the shopfront's own depth; a room starts behind it
var model: Node3D
var shut: Node3D                     # what closes the doorway for now
var orbits: Array = []
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func setup(h: Node3D, d: Dictionary, up: bool) -> void:
	host = h; shop = d; upper = up; deep = 1.4 if up else 3.0; var wide := 2.0 if up else 2.2; var tall := 2.05 if up else 2.8; var top := 2.75 if up else 4.2
	kind = "empty" if d.is_empty() else "soon" if d.soon else "room" if d.get("room", "") != "" else "away"
	if kind == "empty":
		model = Build.piece(M + ("upper_empty.glb" if up else "front_empty.glb"), {"main": "8e8296", "accent": "d9a441"}); add_child(model); var at := model.find_child("poster", true, false) as Node3D
		var p := at.position if at else Vector3(0, 1.5, 0.2); add_child(Build.box(p + Vector3(0, 0, 0.012), Vector3(1.3, 0.74, 0.02) if up else Vector3(1.5, 0.94, 0.02), "white")); var l := Build.label("YOUR SHOP\nHERE", plain, 1.1, 0.5, Color.html("c93f73")); l.position = p + Vector3(0, 0, 0.03); add_child(l)
		Build.solid(self, Vector3(0, top * 0.5, -0.2), Vector3(8, top, 0.5)); return
	var tint := {"main": d.colors[0], "accent": d.colors[1]}; tint.merge(GLOW.get(d.look, {}))
	model = Build.piece(M + (HIGH.get(d.look, "upper_plain") if up else LOW.get(d.look, "front_plain")) + ".glb", tint, Vector3(7.4, top, 0.3)); add_child(model)
	orbits = model.find_children("orbit_*", "Node3D", true, false)
	var s := model.find_child("sign", true, false) as Node3D; var dark := Color.html(d.colors[0]).get_luminance() > 0.5
	var name_ := Build.label(d.sign, FONTS.get(d.look, plain), 4.1 if up else 4.5, 0.34 if up else 0.86, Color.html(d.colors[1]) if dark else Color.html(d.colors[1]).lightened(0.22), 1.0 if dark else 1.35)
	name_.position = (s.position if s else Vector3(0, top - 0.5, 0.2)) + Vector3(0, 0, 0.03); add_child(name_)
	# the wall around the doorway, and the sides of the way in
	var side := (8.0 - wide) * 0.5
	for x: float in [-1.0, 1.0]: Build.solid(self, Vector3(x * (wide + side) * 0.5, top * 0.5, -0.1), Vector3(side, top, 0.5)); Build.solid(self, Vector3(x * (wide * 0.5 + 0.1), 1.6, -1.6), Vector3(0.2, 3.2, 3.2))
	Build.solid(self, Vector3(0, tall + (top - tall) * 0.5 + 0.02, -0.1), Vector3(wide, top - tall, 0.5)); Build.solid(self, Vector3(0, -0.25, -1.6), Vector3(wide + 0.4, 0.5, 3.4))
	if d.get("signin", false): _notice()
	if kind == "soon":
		add_child(Build.piece(M + ("shutter_upper.glb" if up else "shutter_door.glb"), {}, Vector3(wide, tall, 0.08))); Build.solid(self, Vector3(0, 1.4, 0), Vector3(wide, 2.8, 0.3))
		add_child(Build.box(Vector3(0, 1.42, 0.1), Vector3(1.6, 0.44, 0.03), "white")); var o := Build.label("OPENING SOON", plain, 1.4, 0.26, Color.html("0f7f86")); o.position = Vector3(0, 1.42, 0.12); add_child(o)
	elif kind == "room": shut = Node3D.new(); add_child(shut); Build.solid(shut, Vector3(0, 1.5, -1.9), Vector3(wide, 3.0, 0.3))
	host.add_target({"id": "shop:" + str(d.id), "node": self, "at": Vector3(0, 1.75, 0.0), "reach": 5.5, "title": str(d.name), "text": _text(), "verb": "" if kind == "soon" else "go in", "act": enter})

func _text() -> String:
	var t := str(shop.tagline)
	if kind == "soon": return t + "\nOpening soon."
	if kind == "away": return t + "\nThis leaves the mall and opens %s%s" % [shop.host, ", where you sign in." if shop.get("signin", false) else "."]
	return t

## A small standing notice beside the door, so nobody is surprised by a sign-in page.
func _notice() -> void:
	var n := Build.piece(M + "notice.glb", {}, Vector3(0.7, 1.2, 0.05)); n.position = Vector3(1.8, 0, 0.7); n.rotation.y = -0.25; add_child(n); Build.solid(self, Vector3(1.8, 0.6, 0.7), Vector3(0.7, 1.2, 0.3), Vector3(0, -0.25, 0))
	var at := n.find_child("text", true, false) as Node3D; var l := Build.label("SIGN-IN\nNEEDED", plain, 0.54, 0.25, Color.html("fffaf1")); l.position = (at.position if at else Vector3(0, 0.7, 0.03)) + Vector3(0, 0, 0.012); n.add_child(l)

## Where a room behind this shop begins.
func room_at() -> Transform3D: return global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -deep))

## The room behind has arrived: take away what closed the way through.
func open_up() -> void:
	var b := model.find_child("backdrop", true, false); if b: b.queue_free()
	if shut: shut.queue_free(); shut = null
	# close the back again around the opening, so nothing outside shows past the displays
	var wall := {"main": shop.colors[0]}
	var top := 2.75 if upper else 4.2; var tall := 2.08 if upper else 2.85
	for x: float in [-1.0, 1.0]: add_child(Build.box(Vector3(x * 2.44, top * 0.5, -deep + 0.03), Vector3(2.6, top, 0.06), "main", wall))
	add_child(Build.box(Vector3(0, (top + tall) * 0.5, -deep + 0.03), Vector3(2.3, top - tall, 0.06), "main", wall)); add_child(Build.box(Vector3(0, top - 0.02, -deep * 0.5), Vector3(7.4, 0.06, deep), "main", wall))

func enter() -> void:
	if kind == "away": host.leave_to(str(shop.id), self)
	elif kind == "room" and shut == null: var t := room_at() * Vector3(0, 0.05, -1.2); host.blink(func() -> void: host.walker.place(t, global_rotation.y))

func _process(dt: float) -> void:
	for i in orbits.size(): (orbits[i] as Node3D).rotate_y(dt * [0.8, 0.45, 0.25][mini(i, 2)])
	if kind == "away" and not host.busy and host.can_move():      # walking in is all it takes
		var p: Vector3 = global_transform.affine_inverse() * host.walker.global_position; if p.z < -0.7 and p.z > -2.5 and absf(p.x) < 1.2 and absf(p.y) < 1.5: enter()
