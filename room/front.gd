class_name Front
extends Node3D
## One shop unit. It faces +Z; the door is in the middle.

const MODELS := {"neon": "front_arcade", "space": "front_space", "books": "front_books", "plain": "front_plain"}
const FONTS := {"neon": preload("res://fonts/Monoton-Regular.ttf"), "space": preload("res://fonts/Audiowide-Regular.ttf"),
	"books": preload("res://fonts/CinzelDecorative-Bold.ttf"), "plain": preload("res://fonts/Righteous-Regular.ttf")}
var shop: Dictionary = {}
var open := false
var orbits: Array[Node3D] = []

func setup(d: Dictionary) -> void:
	shop = d
	var body: Font = FONTS.plain
	if d.is_empty():
		var e := Kit.piece("front_empty", {"colors": ["8e8296", "d9a441"]}, Vector3(7.4, 4.2, 0.3)); add_child(e)
		var at := e.find_child("poster", true, false) as Node3D
		var p := at.position if at else Vector3(0, 1.6, 0.2)
		add_child(Kit.box(p + Vector3(0, 0, 0.012), Vector3(1.5, 0.94, 0.02), "white"))
		var l := Kit.label("YOUR SHOP\nHERE", body, 1.25, 0.6, Color.html("c93f73")); l.position = p + Vector3(0, 0, 0.03); add_child(l)
		return
	open = not d.soon
	var m := Kit.piece(MODELS.get(d.look, "front_plain"), d, Vector3(7.4, 4.2, 0.3)); add_child(m)
	for n: Node3D in m.find_children("orbit_*", "Node3D", true, false): orbits.append(n)
	var s := m.find_child("sign", true, false) as Node3D
	var sign_ := Kit.label(d.sign, FONTS.get(d.look, body), 4.5, 0.86, Color.html(d.colors[1]).lightened(0.22), 1.35)
	sign_.position = (s.position if s else Vector3(0, 3.5, 0.2)) + Vector3(0, 0, 0.03); add_child(sign_)
	if d.soon:
		add_child(Kit.piece("shutter_door", d, Vector3(2.2, 2.8, 0.08)))
		add_child(Kit.box(Vector3(0, 1.62, 0.1), Vector3(1.7, 0.5, 0.03), "white"))
		var o := Kit.label("OPENING SOON", body, 1.5, 0.3, Color.html("0f7f86")); o.position = Vector3(0, 1.62, 0.12); add_child(o)
	if d.signin: _notice()

## A small standing notice beside the door, so nobody is surprised by a sign-in page.
func _notice() -> void:
	var n := Kit.piece("notice", {}, Vector3(0.7, 1.2, 0.05)); n.position = Vector3(1.8, 0, 0.85); n.rotation.y = -0.25; add_child(n)
	var at := n.find_child("text", true, false) as Node3D
	var l := Kit.label("SIGN-IN\nNEEDED", FONTS.plain, 0.54, 0.25, Color.html("fffaf1")); l.position = (at.position if at else Vector3(0, 0.7, 0.03)) + Vector3(0, 0, 0.012); n.add_child(l)

func _process(dt: float) -> void:
	for i in orbits.size(): orbits[i].rotate_y(dt * [0.8, 0.45, 0.25][mini(i, 2)])
