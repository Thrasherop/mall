extends Node3D
## Everything that can be used by hand, put where the building has it. The only script the mall itself needs to know: see ../../CONNECT.md.

const Things := preload("res://works/things.gd")
const Floor := preload("res://works/floor.gd")
const Umbrellas := preload("res://works/umbrellas.gd")
const Lockers := preload("res://works/lockers.gd")
const Desk := preload("res://works/desk.gd")
const Stalls := preload("res://works/stalls.gd")

var things: Node
var ground: Node                     # the floor that keeps things
var stand: Node3D
var lockers: Node3D
var desk: Node3D
var stalls: Array[Node3D] = []

## host: main.gd. look: look_rooms.gd, after its build(). heights: how high each floor is.
func setup(host: Node3D, look: Node3D, heights: Array) -> void:
	name = "Works"; things = _part(Things, "Things"); things.setup(host, look._paint); ground = _part(Floor, "Floor"); ground.setup(host, things, heights)
	stand = _part(Umbrellas, "Umbrellas", look.stand_at, look.get_node("Umbrellas")); stand.setup(host, things)
	lockers = _part(Lockers, "Lockers", look.lockers_at, look.get_node("Lockers")); lockers.setup(host, things, look.lockers); desk = _part(Desk, "Desk", look.lockers_at, look.get_node("Lockers")); desk.setup(host, lockers)
	for b: Dictionary in look.baths: var s: Node3D = _part(Stalls, "Stalls%d" % (stalls.size() + 1), b.frame, b.inner); s.setup(host, b.many, b.rows); stalls.append(s)

func _part(script: GDScript, n: String, at := Transform3D.IDENTITY, on: Node = self) -> Node:
	var p: Node = script.new(); p.name = n; on.add_child(p); if p is Node3D: p.global_transform = at
	return p

## True if this key does nothing now, because a thing is on its way between a hand, the floor and a locker.
func ties(what: String) -> bool: return lockers.ties(what) or not ground.waiting.is_empty() and what in ["use", "away", "drop"]

## For the tests: "works" tells everything, "locker" 7 stands before that one, "thing" 0 looks at the first thing in the open one, "aim" id before a target.
func test(a: Array) -> bool:
	var host: Node3D = lockers.host; var w: Node3D = host.walker
	match str(a[0]):
		"works": host.js.told(JSON.stringify(report()))
		"locker": var b: Array = lockers.before(int(a[1])); w.place(Vector3(b[0].x, lockers.global_position.y + 0.05, b[0].z), b[1]); _face(w, b[2])
		"thing": _face(w, (lockers.boxes[lockers.opened] as Node3D).to_global(lockers.shown[int(a[1])].mid))
		"aim": for t: Dictionary in host.targets: if t.id == str(a[1]): var n: Node3D = t.node; var to := n.to_global(t.at); var way := Vector3(0, 0, 1.0).rotated(Vector3.UP, (stand if n.get_parent() == stand else n).global_rotation.y) if not str(a[1]).begins_with("floor:") else Vector3(0.8, 0, 0.6); way *= 1.2; w.place(Vector3(to.x + way.x, floorf(to.y / 6.0 + 0.01) * 6.0 + 0.05, to.z + way.z), 0.0); _face(w, to)
		"stall": var d: Dictionary = stalls[int(a[1])].doors[int(a[2])]; var f: Transform3D = stalls[int(a[1])].global_transform * Transform3D(Basis(Vector3.UP, d.closed), d.at); w.place(f * Vector3(d.wide * 0.5, 0.05, 1.3), 0.0); _face(w, (d.t.node as Node3D).to_global(d.t.at))
		_: return false
	return true
func _face(w: Node3D, p: Vector3) -> void: var d: Vector3 = p - w.global_position - Vector3(0, w.EYE, 0); w.yaw = atan2(-d.x, -d.z); w.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func report() -> Dictionary: return {"lockers": lockers.report(), "lying": ground.lying.size(), "drops": ground.host.drops.is_valid(), "stand": stand.stand.map(func(n: Variant) -> bool: return n != null), "doors": stalls.map(func(s: Node3D) -> Array: return s.doors.map(func(d: Dictionary) -> Array: return [snappedf(d.now, 0.01), not d.shape.disabled])), "busy": stalls.map(func(s: Node3D) -> int: return s.busy.size())}
