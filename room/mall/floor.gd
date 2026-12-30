extends Node
## Things that visitors put down on the floor, for others to find. The page (site/shared/together.js) talks to the shared service; this
## finds a place for a thing, shows what lies there, and picks it up again. Without the service nothing of it shows: host.drops stays empty.

const Build := preload("res://kit/build.gd")
const NAMES := {"prize": "A prize", "can": "A can", "pretzel": "A pretzel"}
const FLOORS: Array[float] = [0.0, 4.6]
const HELD := {"prize": [0.7, Vector3(0.1, 0.2, 0), Vector3(0.18, -0.17, -0.42)], "can": [0.6, Vector3(0.25, 0.4, PI / 2), Vector3(0.2, -0.17, -0.42)], "pretzel": [0.36, Vector3(1.0, 0.3, 0), Vector3(0.15, -0.13, -0.36)]}

var host: Node3D
var lying := {}                      # id -> {item, node}
var known: Array = []                # what the service said last
var waiting := {}                    # what the page is asking for: {"do": "drop" | "take", ...}
var asked := 0
var _cbs: Array = []

func setup(h: Node3D) -> void:
	host = h; if host.js == null: return
	for pair: Array in [["onFloor", _said], ["onFloorDone", _done]]: var cb := JavaScriptBridge.create_callback(pair[1]); _cbs.append(cb); host.js[pair[0]] = cb

## { "on": bool, "items": [ { id, kind, variant, zone, x, y, z, turn } ] }
func _said(a: Array) -> void:
	var d: Variant = JSON.parse_string(str(a[0])); if not d is Dictionary: return
	known = d.get("items", []) if d.get("on", false) else []; host.drops = put_down if d.get("on", false) else Callable(); show_all(); host.say()

## Also when a room has just come: what lies in it couldn't be shown before.
func show_all() -> void:
	var there := {}
	for i: Dictionary in known: there[str(i.id)] = i
	for id: String in lying.keys(): if not there.has(id) or not is_instance_valid(lying[id].node): _away(id)
	for id: String in there: if not lying.has(id): _lay(there[id])

func _zone(n: String) -> Node3D:
	for z: Node3D in host.zones: if str(z.name) == n: return z
	return null

func _lay(i: Dictionary) -> void:
	var zone := _zone(str(i.zone)); if zone == null or not host.makers.has(str(i.kind)): return
	var thing: Node3D = host.makers[str(i.kind)].call(int(i.variant)); if thing == null: return
	var n := Node3D.new(); Build.moves(n); n.position = Vector3(i.x, i.y, i.z); n.rotation.y = i.turn; zone.add_child(n); n.add_child(thing); thing.visible = true; thing.transform = Transform3D(Basis.from_scale(thing.transform.basis.get_scale()), Vector3.ZERO)
	var low := INF; var box := AABB(); var first := true; var all: Array = thing.find_children("*", "MeshInstance3D", true, false); if thing is MeshInstance3D: all.append(thing)
	for m: MeshInstance3D in all:
		if m.mesh == null: continue
		var b := (n.global_transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb(); box = b if first else box.merge(b); first = false; low = minf(low, b.position.y)
	if not first: thing.position -= Vector3(box.get_center().x, low - 0.004, box.get_center().z); Build.shade(n, Vector3.ZERO, Vector2(maxf(box.size.x, 0.08), maxf(box.size.z, 0.08)) * 1.1, 0.5)
	lying[str(i.id)] = {"item": i, "node": n}; var id := str(i.id)
	host.add_target({"id": "floor:" + id, "node": n, "at": Vector3(0, 0.12, 0), "reach": 2.5, "aim": 0.9, "title": NAMES.get(str(i.kind), "Something"), "text": "Someone left it here.", "verb": "pick it up", "empty_hand": true, "act": _pick_up.bind(id)})

func _away(id: String) -> void:
	var n: Variant = lying[id].node; lying.erase(id); host.targets = host.targets.filter(func(t: Dictionary) -> bool: return t.id != "floor:" + id); if is_instance_valid(n): n.queue_free()

# ---------------------------------------------------------------- putting down

## A place on the floor right in front of the visitor, or null: not in a wall, not on the escalator or the lift, not over an edge.
func place() -> Variant:
	var w: CharacterBody3D = host.walker; if not w.is_on_floor() or w.seated() or host.here == null: return null
	var space := w.get_world_3d().direct_space_state; var feet: Vector3 = w.global_position; var way: Vector3 = -w.cam.global_basis.z; way.y = 0.0; if way.length() < 0.05: way = Vector3.FORWARD.rotated(Vector3.UP, w.yaw)
	way = way.normalized()
	for far: float in [0.85, 0.65, 0.5]:
		var from: Vector3 = feet + Vector3(0, 0.35, 0); var to: Vector3 = from + way * far
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + way * 0.14, 0xFFFFFFFF, [w.get_rid()])).is_empty(): continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3(0, -0.6, 0), 0xFFFFFFFF, [w.get_rid()])); if hit.is_empty() or hit.normal.y < 0.95 or not hit.collider is StaticBody3D or hit.collider is AnimatableBody3D or hit.collider.has_meta("carry"): continue
		var at: Vector3 = host.here.global_transform.affine_inverse() * (hit.position as Vector3)
		for y in FLOORS: if absf(at.y - y) < 0.1: return Vector3(at.x, y, at.z)
	return null

func put_down() -> void:
	if not waiting.is_empty(): return
	var at: Variant = place(); if at == null: host.tell("There's no room for it here."); return
	var w: Dictionary = host.held.drop; asked += 1; waiting = {"do": "drop", "n": asked, "held": host.held}
	host.js.floorDrop(asked, JSON.stringify({"kind": w.kind, "variant": int(w.variant), "zone": str(host.here.name), "x": at.x, "y": at.y, "z": at.z, "turn": fposmod(host.walker.yaw - host.here.global_rotation.y, TAU)}))

func _pick_up(id: String) -> void:
	if not waiting.is_empty() or not lying.has(id): return
	asked += 1; waiting = {"do": "take", "n": asked}; host.js.floorTake(asked, id)

## The service answered: (number, JSON). Only now does the thing change hands, so nothing is there twice or lost.
func _done(a: Array) -> void:
	if waiting.is_empty() or int(a[0]) != int(waiting.n): return
	var was := waiting; waiting = {}; var d: Variant = JSON.parse_string(str(a[1])); var item: Variant = d.get("item") if d is Dictionary else null
	if not item is Dictionary: host.tell(str(d.get("message", "That didn't work.")) if d is Dictionary else "That didn't work."); return
	if was.do == "drop":
		if is_same(host.held, was.held): _gone(host.held)
		known.append(item); host.sound("thud", host.walker, -16.0); show_all()
	else: known = known.filter(func(i: Dictionary) -> bool: return str(i.id) != str(item.id)); show_all(); _into_hand(item)

## It lies on the floor now, so it leaves the hand. A machine's own thing goes back where it came from: the next visitor can win it again.
func _gone(h: Dictionary) -> void:
	var n: Node3D = host.let_go()
	if h.get("stray", false) or not is_instance_valid(h.from): n.queue_free()
	elif h.has("spent"): h.spent.call(n)
	else: n.reparent(h.from, false); n.transform = h.was; n.visible = true

func _into_hand(i: Dictionary) -> void:
	if not host.makers.has(str(i.kind)): return
	var n: Node3D = host.makers[str(i.kind)].call(int(i.variant)); if n == null: return
	var p: Array = HELD.get(str(i.kind), HELD.prize); host.add_child(n); Build.moves(n); n.visible = true; n.global_position = host.walker.cam.global_position + host.walker.cam.global_basis * Vector3(0, -0.6, -0.8)
	host.take({"id": str(i.kind), "kind": str(i.kind), "drop": {"kind": str(i.kind), "variant": int(i.variant)}, "stray": true, "node": n, "title": NAMES.get(str(i.kind), "Something"), "verb": "", "away": "", "back": false, "size": p[0], "pose": Transform3D(Basis.from_euler(p[1]), p[2])})
