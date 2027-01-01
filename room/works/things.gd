extends Node
## The loose things of the mall: what each is called, how it looks in the hand, on the floor and in a locker. One place for all of them, so
## the floor, the lockers and the stand agree. A thing is {kind, variant}, as in /floor.json and mall-db.
## A shop that has its own model of a thing says so with host.makers[kind], as in the present mall; that one is then used everywhere.

const Shapes := preload("res://shapes.gd")
const LOCK := "res://parts/lockers/"
const TITLES := {"prize": "A prize", "can": "A can", "pretzel": "A pretzel", "umbrella": "An umbrella"}
const MODELS := {"prize": "cup", "can": "can"}                       # until the arcade brings its own
## In the hand: how large, turned how, and where before the eyes.
const HELD := {"prize": [0.7, Vector3(0.1, 0.2, 0), Vector3(0.18, -0.17, -0.42)], "can": [0.6, Vector3(0.25, 0.4, PI / 2), Vector3(0.2, -0.17, -0.42)], "pretzel": [0.36, Vector3(1.0, 0.3, 0), Vector3(0.15, -0.13, -0.36)]}
const SHUT := [0.8, Vector3(-0.35, 0.2, -0.25), Vector3(0.24, -0.27, -0.5)]       # an umbrella in the hand, closed
const OPEN := [0.62, Vector3(-0.06, 0, -0.08), Vector3(0.25, -0.09, -0.36)]          # and open, over one's head

var host: Node3D
var paint: Callable                  # (material, model, node, tint) -> material: the one from look_rooms.gd

func setup(h: Node3D, painter: Callable) -> void: host = h; paint = painter

func title(kind: String) -> String: return TITLES.get(kind, "Something")
func pose(a: Array) -> Transform3D: return Transform3D(Basis.from_euler(a[1]), a[2]).scaled_local(Vector3.ONE * float(a[0]))

## One of the models in parts/lockers, with its colours.
func model(file: String, tint := 0) -> Node3D:
	var n: Node = (load(LOCK + file + ".glb") as PackedScene).instantiate(); var list := n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: list.append(n)
	for m: MeshInstance3D in list:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, paint.call(m.mesh.surface_get_material(i), file, str(m.name), tint))
	var out := Node3D.new(); out.add_child(n); return out

## A new one, standing upright. An umbrella has both its shapes in it, see unfold().
func make(kind: String, variant: int) -> Node3D:
	if kind == "umbrella":
		var u := Node3D.new(); for s: String in ["folded", "open"]: var n := model(s, posmod(variant - 1, 4)); n.name = s; n.visible = s == "folded"; u.add_child(n)
		return u
	if host.makers.has(kind): var own: Node3D = host.makers[kind].call(variant); if own: own.visible = true; return own
	if MODELS.has(kind): return model(MODELS[kind])
	var p := Node3D.new(); var b := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(0.07, 0.06, 0.07); box.material = _card(); b.mesh = box; b.position.y = 0.03; p.add_child(b); return p      # a small parcel, for a kind whose model isn't here
static var _paper: StandardMaterial3D
func _card() -> Material:
	if _paper == null: _paper = Shapes.even(StandardMaterial3D.new()); _paper.albedo_color = Color("c9a06a")
	return _paper

## As it lies on the floor.
func lay(kind: String, variant: int) -> Node3D:
	var n := make(kind, variant); if kind != "umbrella": return n
	var flat := Node3D.new(); flat.add_child(n); n.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO); return flat

func size(n: Node3D) -> AABB:
	var out := AABB(); var first := true; var list: Array = n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: list.append(n)
	for m: MeshInstance3D in list:
		if m.mesh == null: continue
		var t := Transform3D.IDENTITY; var p: Node = m; var seen := true
		while p != n: t = (p as Node3D).transform * t; seen = seen and (p as Node3D).visible; p = p.get_parent()
		if not seen: continue
		var b := t * m.mesh.get_aabb(); out = b if first else out.merge(b); first = false
	return out

## Puts one into the visitor's hand that comes from the floor or from a locker.
func into_hand(kind: String, variant: int, from := Transform3D.IDENTITY) -> void:
	var n := make(kind, variant); host.add_child(n); n.global_transform = from if from != Transform3D.IDENTITY else Transform3D(Basis.IDENTITY, host.walker.cam.global_position + host.walker.cam.global_basis * Vector3(0, -0.6, -0.8))
	var t := {"id": kind, "kind": kind, "drop": {"kind": kind, "variant": variant}, "stray": true, "node": n, "title": title(kind), "verb": "", "away": "", "back": false}
	t.merge(as_umbrella(n) if kind == "umbrella" else _held(kind), true); host.take(t)
func _held(kind: String) -> Dictionary: var p: Array = HELD.get(kind, HELD.prize); return {"size": p[0], "pose": Transform3D(Basis.from_euler(p[1]), p[2])}

## What every umbrella in a hand can do: E opens and closes it. It closes by itself when it is put away.
func as_umbrella(n: Node3D) -> Dictionary:
	var t := {"kind": "umbrella", "title": "Umbrella", "verb": "open it", "size": SHUT[0], "pose": Transform3D(Basis.from_euler(SHUT[1]), SHUT[2])}
	t["act"] = func() -> void:
		var open: bool = not (n.get_node("open") as Node3D).visible; unfold(n, open); host.held.verb = "close it" if open else "open it"
		create_tween().tween_property(n, "transform", pose(OPEN if open else SHUT), 0.25); host.say()
	t["fold"] = func() -> void: unfold(n, false)
	return t
func unfold(n: Node3D, open: bool) -> void:
	var a := n.get_node("open") as Node3D; if a.visible == open: return
	a.visible = open; (n.get_node("folded") as Node3D).visible = not open; host.sound("puff", n)
	if open: a.scale = Vector3(0.2, 1.1, 0.2); n.create_tween().tween_property(a, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## It lies on the floor or in a locker now, so it leaves the hand. What belongs to a shop goes back there: the next visitor can have it again.
func gone(h: Dictionary) -> void:
	var n: Node3D = host.let_go()
	if h.has("fold"): h.fold.call()
	if h.get("stray", false) or not is_instance_valid(h.from): n.queue_free()
	elif h.has("spent"): h.spent.call(n)
	else: n.reparent(h.from, false); n.transform = h.was; n.visible = true
