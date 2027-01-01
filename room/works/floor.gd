extends Node
## Things that visitors put down on the floor, for others to find. The same as room/mall/floor.gd in the present mall, and the same page
## script (site/shared/together.js); new are only the floors' heights, and that names, looks and hands come from things.gd.
## Without the service nothing of it shows: host.drops stays empty.

const Build := preload("res://kit/build.gd")
## Before every zone's name, as the service keeps it. What was put down in another building, with its names and measures, then belongs to no
## zone here, and isn't shown. tools/floor.mjs has the same word.
const HERE := "Oval"

var host: Node3D
var things: Node
var floors: Array = [0.0]            # how high each floor is
var lying := {}                      # id -> {item, node}
var known: Array = []                # what the service said last
var waiting := {}                    # what the page is asking for: {"do": "drop" | "take", ...}
var asked := 0
var _cbs: Array = []

func setup(h: Node3D, t: Node, heights: Array) -> void:
	host = h; things = t; floors = heights; if host.js == null: return
	for pair: Array in [["onFloor", _said], ["onFloorDone", _done]]: var cb := JavaScriptBridge.create_callback(pair[1]); _cbs.append(cb); host.js[pair[0]] = cb

## { "on": bool, "items": [ { id, kind, variant, zone, x, y, z, turn } ] }
func _said(a: Array) -> void:
	var d: Variant = JSON.parse_string(str(a[0])); if not d is Dictionary: return
	known = d.get("items", []) if d.get("on", false) else []; host.drops = put_down if d.get("on", false) else Callable(); show_all(); host.say()

func show_all() -> void:
	var there := {}
	for i: Dictionary in known: there[str(i.id)] = i
	for id: String in lying.keys(): if not there.has(id) or not is_instance_valid(lying[id].node): _away(id)
	for id: String in there: if not lying.has(id): _lay(there[id])

func _zone(n: String) -> Node3D:
	for z: Node3D in host.zones: if HERE + str(z.name) == n: return z
	return null

func _lay(i: Dictionary) -> void:
	var zone := _zone(str(i.zone)); if zone == null: return
	var thing: Node3D = things.lay(str(i.kind), int(i.variant)); var n := Node3D.new(); Build.moves(n); n.position = Vector3(i.x, i.y, i.z); n.rotation.y = i.turn; zone.add_child(n); n.add_child(thing)
	thing.transform = Transform3D(Basis.from_scale(thing.transform.basis.get_scale()), Vector3.ZERO); var box: AABB = things.size(n); thing.position -= Vector3(box.get_center().x, box.position.y - 0.004, box.get_center().z); Build.shade(n, Vector3.ZERO, Vector2(maxf(box.size.x, 0.08), maxf(box.size.z, 0.08)) * 1.1, 0.5)
	var id := str(i.id); lying[id] = {"item": i, "node": n}
	host.add_target({"id": "floor:" + id, "node": n, "at": Vector3(0, 0.12, 0), "reach": 2.5, "aim": 0.9, "title": things.title(str(i.kind)), "text": "Someone left it here.", "verb": "pick it up", "empty_hand": true, "act": _pick_up.bind(id)})

func _away(id: String) -> void:
	var n: Variant = lying[id].node; lying.erase(id); host.targets = host.targets.filter(func(t: Dictionary) -> bool: return t.id != "floor:" + id); if is_instance_valid(n): n.queue_free()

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
		for y: float in floors: if absf(at.y - y) < 0.1: return Vector3(at.x, y, at.z)
	return null

func put_down() -> void:
	if not waiting.is_empty(): return
	var at: Variant = place(); if at == null: host.tell("There's no room for it here."); return
	var w: Dictionary = host.held.drop; asked += 1; waiting = {"do": "drop", "n": asked, "held": host.held}
	host.js.floorDrop(asked, JSON.stringify({"kind": w.kind, "variant": int(w.variant), "zone": HERE + str(host.here.name), "x": at.x, "y": at.y, "z": at.z, "turn": fposmod(host.walker.yaw - host.here.global_rotation.y, TAU)}))

func _pick_up(id: String) -> void:
	if not waiting.is_empty() or not lying.has(id): return
	asked += 1; waiting = {"do": "take", "n": asked}; host.js.floorTake(asked, id)

## The service answered: (number, JSON). Only now does the thing change hands, so nothing is there twice or lost.
func _done(a: Array) -> void:
	if waiting.is_empty() or int(a[0]) != int(waiting.n): return
	var was := waiting; waiting = {}; var d: Variant = JSON.parse_string(str(a[1])); var item: Variant = d.get("item") if d is Dictionary else null
	if not item is Dictionary: host.tell(str(d.get("message", "That didn't work.")) if d is Dictionary else "That didn't work."); return
	if was.do == "drop":
		if is_same(host.held, was.held): things.gone(host.held)
		known.append(item); host.sound("thud", host.walker, -16.0); show_all()
	else: known = known.filter(func(i: Dictionary) -> bool: return str(i.id) != str(item.id)); show_all(); things.into_hand(str(item.kind), int(item.variant))
