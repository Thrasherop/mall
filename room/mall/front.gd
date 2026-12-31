extends Node3D
## One shop unit. It faces +Z; the door is in the middle. What happens at the door:
##   room      another room of the mall is behind it: walk through (it opens when that room has arrived)
##   away      a different website: walking in leaves the mall
##   soon      closed with a grille          empty   nobody has moved in yet

const Build := preload("res://kit/build.gd")
const M := "res://mall/models/"
const LOW := {"neon": "front_arcade", "books": "front_books", "stable": "front_stable", "blocks": "front_blocks", "gallery": "front_gallery", "plain": "front_plain"}
const HIGH := {"neon": "upper_arcade", "blocks": "upper_blocks", "gallery": "upper_gallery", "plain": "upper_plain"}
const GLOW := {"neon": {"glow_a": "ff4fd8", "glow_b": "36e2ec"}, "blocks": {"glow_a": "ffc861"}, "gallery": {"glow_a": "fff1d6"}, "stable": {"glow_a": "ffd9a0", "walnut": "4a2f1e"}}
const SIDES := {"neon": 2.205, "books": 3.0, "stable": 2.9, "blocks": 2.9, "gallery": 2.9}      # how far back a shopfront model has sides of its own along the way in
const FONTS := {"neon": preload("res://mall/fonts/Monoton-Regular.ttf"), "books": preload("res://mall/fonts/CinzelDecorative-Bold.ttf"), "gallery": preload("res://mall/fonts/CinzelDecorative-Bold.ttf")}

var host: Node3D
var shop := {}
var kind := "empty"
var upper := false
var room: Variant = null             # where the room begins, if it lies behind more fronts than this one
var deep := 3.0                      # the shopfront's own depth; a room starts behind it
var model: Node3D
var shut: Node3D                     # what closes the doorway for now
var portal: Node3D                   # what you see in the doorway until the room is there
var glass: ShaderMaterial
var words: Label3D
var part := 0.0
var target := {}
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func setup(h: Node3D, d: Dictionary, up: bool, again := false) -> void:
	for x: float in [-1.0, 1.0]: add_child(Build.box(Vector3(x * 3.825, 1.37 if up else 2.08, -0.62), Vector3(0.35, 2.74 if up else 4.14, 1.2), "main", {"main": d.colors[0] if not d.is_empty() else "8e8296"}))
	host = h; shop = d; upper = up; deep = 1.4 if up else 3.0; var wide := 2.0 if up else 2.2; var tall := 2.05 if up else 2.8; var top := 2.75 if up else 4.2
	kind = "empty" if d.is_empty() else "soon" if d.soon else "room" if d.get("room", "") != "" else "away"
	if kind == "empty":
		model = Build.piece(M + ("upper_empty.glb" if up else "front_empty.glb"), {"main": "8e8296", "accent": "d9a441"}); add_child(model); var at := model.find_child("poster", true, false) as Node3D
		var p := at.position if at else Vector3(0, 1.5, 0.2); add_child(Build.box(p + Vector3(0, 0, 0.012), Vector3(1.3, 0.74, 0.02) if up else Vector3(1.5, 0.94, 0.02), "white")); var l := Build.label("YOUR SHOP\nHERE", plain, 1.1, 0.5, Color.html("c93f73")); l.position = p + Vector3(0, 0, 0.03); add_child(l)
		Build.solid(self, Vector3(0, top * 0.5, -0.2), Vector3(8, top, 0.5)); return
	var tint := {"main": d.colors[0], "accent": d.colors[1]}; tint.merge(GLOW.get(d.look, {}))
	model = Build.piece(M + (HIGH.get(d.look, "upper_plain") if up else LOW.get(d.look, "front_plain")) + ".glb", tint, Vector3(7.4, top, 0.3)); add_child(model)
	Build.moves(model.find_child("backdrop", true, false)); var s := model.find_child("sign", true, false) as Node3D; var dark := Color.html(d.colors[0]).get_luminance() > 0.5
	var name_ := Build.label(d.sign, FONTS.get(d.look, plain), 4.1 if up else 4.5, 0.34 if up else 0.86, Color.html(d.colors[1]) if dark else Color.html(d.colors[1]).lightened(0.22), 1.0 if dark else 1.35)
	name_.position = (s.position if s else Vector3(0, top - 0.5, 0.2)) + Vector3(0, 0, 0.03); add_child(name_)
	# the wall around the doorway, and the sides of the way in
	var side := (8.0 - wide) * 0.5
	for x: float in [-1.0, 1.0]: Build.solid(self, Vector3(x * (wide + side) * 0.5, top * 0.5, -0.1), Vector3(side, top, 0.5)); Build.solid(self, Vector3(x * (wide * 0.5 + 0.1), 1.6, 0.05 - deep * 0.5), Vector3(0.2, 3.2, deep + 0.1))      # no deeper than the way in, or it stands unseen in the room behind
	Build.solid(self, Vector3(0, tall + (top - tall) * 0.5, 0.075 - deep * 0.5), Vector3(wide, top - tall, deep + 0.15)); Build.solid(self, Vector3(0, -0.25, -1.6), Vector3(wide + 0.4, 0.5, 3.4))
	if d.get("signin", false): _notice()
	if kind == "soon":
		add_child(Build.piece(M + ("shutter_upper.glb" if up else "shutter_door.glb"), {}, Vector3(wide, tall, 0.08))); Build.solid(self, Vector3(0, 1.4, 0), Vector3(wide, 2.8, 0.3))
		add_child(Build.box(Vector3(0, 1.42, 0.1), Vector3(1.6, 0.44, 0.03), "white")); var o := Build.label("LOADING SOON", plain, 1.4, 0.26, Color.html("0f7f86")); o.position = Vector3(0, 1.42, 0.12); add_child(o)
	elif kind == "room":
		shut = Node3D.new(); Build.moves(shut); add_child(shut); Build.solid(shut, Vector3(0, 1.5, -1.0), Vector3(wide, 3.0, 0.3))
		portal = Node3D.new(); Build.moves(portal); portal.position = Vector3(0, 0, -0.9); add_child(portal); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(wide, tall); m.mesh = q; m.position.y = tall * 0.5
		glass = ShaderMaterial.new(); glass.shader = preload("res://mall/shaders/portal.gdshader"); glass.set_shader_parameter("size", q.size); glass.set_shader_parameter("one", Color.html(tint.get("glow_a", d.colors[1]))); glass.set_shader_parameter("two", Color.html(tint.get("glow_b", d.colors[1]))); m.material_override = glass; portal.add_child(m)
	target = {"id": "shop:" + str(d.id) + (":%d:%d" % [2 if up else 1, roundi(-position.z)] if again else ""), "node": self, "at": Vector3(0, 1.75, 0.0), "reach": 5.5, "title": str(d.name), "text": _text(), "verb": "go in" if kind == "away" else "", "act": enter}; host.add_target(target)      # a room is entered by walking in; only a door that leaves the mall asks
	if kind == "room": waiting(0.0)

func _text() -> String:
	var t := str(shop.tagline)
	if kind == "soon": return t + "\nOpening soon."
	if kind == "away": return t + "\nThis leaves the mall and opens %s%s" % [shop.host, ", where you sign in." if shop.get("signin", false) else "."]
	return t

## A small standing notice beside the door, so nobody is surprised by a sign-in page.
func _notice() -> void:
	var n := Build.piece(M + "notice.glb", {}, Vector3(0.7, 1.2, 0.05)); n.position = Vector3(1.8, 0, 0.7); n.rotation.y = -0.25; add_child(n); Build.solid(self, Vector3(1.8, 0.6, 0.7), Vector3(0.7, 1.2, 0.3), Vector3(0, -0.25, 0))
	var at := n.find_child("text", true, false) as Node3D; var l := Build.label("SIGN-IN\nNEEDED", plain, 0.54, 0.25, Color.html("fffaf1")); l.position = (at.position if at else Vector3(0, 0.7, 0.03)) + Vector3(0, 0, 0.012); n.add_child(l)

## Where the way in ends, and where the room behind this shop begins: the same, unless the shop has several fronts.
func way_in() -> Transform3D: return global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -deep))
func room_at() -> Transform3D: return (get_parent() as Node3D).global_transform * (room as Transform3D) if room is Transform3D else way_in()

## The room behind is still on its way (0 to 1), or it couldn't be fetched (-1).
func waiting(p: float) -> void:
	if portal == null: return
	part = p; var bad := p < 0.0; glass.set_shader_parameter("part", maxf(p, 0.0)); glass.set_shader_parameter("still", 1.0 if bad else 0.0)
	if words: words.free()
	words = Build.label("COULDN'T\nOPEN" if bad else "LOADING\n%d%%" % int(p * 100.0), plain, 1.5, 0.52, Color.html("fffaf1"), 1.15); words.position = Vector3(0, 1.6, 0.03); portal.add_child(words)
	target.text = str(shop.tagline) + ("\nIt couldn't be loaded." if bad else "\nThe room is still loading. The door opens by itself."); target.verb = "try again" if bad else ""

## The room behind has arrived: take away what closed the way through.
func open_up(zone: Node3D) -> void:
	var top := 2.75 if upper else 4.2; var wide := 2.0 if upper else 2.2; var tall := 2.05 if upper else 2.8
	# From far away the room isn't drawn. This keeps the sky outside from shining through its doorway then.
	var veil := MeshInstance3D.new(); var vq := QuadMesh.new(); vq.size = Vector2(wide + 0.1, tall + 0.05); veil.mesh = vq; Build.moves(veil); veil.position = Vector3(0, tall * 0.5, -deep + 0.005); veil.material_override = Build.mat("glow_v", {"glow_v": Color.html(shop.colors[0]).darkened(0.45).to_html(false)}); add_child(veil); veil.visible = not zone.visible
	zone.visibility_changed.connect(func() -> void: veil.visible = not zone.visible)
	var b := model.find_child("backdrop", true, false); if b: b.queue_free()
	if shut: shut.queue_free(); shut = null
	target.text = _text(); target.verb = ""
	if portal: words.free(); var p := portal; portal = null; var t := create_tween(); t.tween_method(func(k: float) -> void: glass.set_shader_parameter("gone", k), 0.0, 1.0, 0.7); t.tween_callback(p.queue_free)
	# Close the back again around the opening, 1 cm in front of where the room begins, so it never lies in one plane with the room's own wall.
	# The way in gets sides and a ceiling of its own, as wide and high as what you bump into. They run from behind the door frame right up to
	# the room, so the displays and the back of the shopfront can't be seen from the doorway. Upstairs the frames are only 11 to 14 cm deep:
	# there they begin inside the frame, 6 mm behind its faces, so no slit is left between the two.
	var wall := {"main": shop.colors[0]}; var from: float = 0.09 if upper else SIDES.get(shop.look, 0.18); var head: float = 0.09 if upper else {"stable": 0.13}.get(shop.look, 0.18); var back := (0.085 if shop.look == "blocks" else 0.07) - deep; var hide := 0.006 if upper else 0.0
	for x: float in [-1.0, 1.0]:
		add_child(Build.box(Vector3(x * (wide * 0.5 + 0.08 + 3.7) * 0.5, top * 0.5, back - 0.03), Vector3(3.62 - wide * 0.5, top, 0.06), "main", wall))
		if from < deep: add_child(Build.box(Vector3(x * (wide * 0.5 + 0.08 + hide * 0.5), tall * 0.5, -(from + deep) * 0.5), Vector3(0.16 - hide, tall, deep - from), "main", wall))
	add_child(Build.box(Vector3(0, tall + 0.05 + (0.006 if upper or shop.look == "stable" else 0.0), -(head + deep) * 0.5), Vector3(wide + 0.32, 0.1, deep - head), "main", wall))
	add_child(Build.box(Vector3(0, (top + tall) * 0.5 + 0.02, back - 0.03), Vector3(wide + 0.32, top - tall - 0.04, 0.06), "main", wall)); add_child(Build.box(Vector3(0, top - 0.02, -deep * 0.5 - 0.02), Vector3(7.4, 0.06, deep - 0.04), "main", wall)); host.join(self)

func enter() -> void:
	if kind == "away": host.leave_to(str(shop.id), self)
	elif kind == "room" and shut == null: var t := way_in() * Vector3(0, 0.05, -1.2); host.blink(func() -> void: host.walker.place(t, global_rotation.y))
	elif kind == "room" and part < 0.0:      # it could not be fetched before: ask again
		waiting(0.0)
		if host.js: host.js.again(str(shop.id))

func _process(_dt: float) -> void:
	if kind == "away" and not host.busy and host.can_move():      # walking in is all it takes
		var p: Vector3 = global_transform.affine_inverse() * host.walker.global_position; if p.z < -0.7 and p.z > -2.5 and absf(p.x) < 1.2 and absf(p.y) < 1.5: enter()
