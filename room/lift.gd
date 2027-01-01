extends Node3D
## A glass lift that stops at any number of floors, with a door on one side downstairs and on the other above, a counterweight and cables.
## Its origin is on the lowest floor, in the middle of its shaft; +Z is the hall. Everything it needs comes with setup().

const Build := preload("res://kit/build.gd")

const HASTE := 1.3                    # how fast it speeds up and slows down
const STAY := 3.5                     # seconds with open doors while someone else waits

var host: Node3D
var m := {}
var floors := 3
var rise := 6.0
var top := 17.0
var id := "lift"
var cab: AnimatableBody3D
var level := 0                        # where it is, or was last
var goal := -1                        # where it is going, or -1
var calls: Array[int] = []
var v := 0.0
var rest := 0.0
var open := 0.0                       # the door here, 0 to 1
var weight: Node3D
var ropes: Array[MeshInstance3D] = []
var leaves: Array = []                # per floor: [left, right, what blocks the way]
var gates := {}                       # the cab's own two doors: side -> [left, right, blocker]
var finish = preload("res://parts/transport/tower.gd").new()

func side(f: int) -> float: return 1.0 if f == 0 else -1.0

func setup(h: Node3D, name_: String, measures: Dictionary, n: int, storey: float, sign_: float) -> void:
	host = h; id = name_; m = measures; floors = n; rise = storey; top = n * storey - float(m.shaft_below_roof); var hw: float = m.half_width; var hd: float = m.half_depth; var dw: float = float(m.door_width) * 0.5
	var tall := 2.25
	for x: float in [-1.0, 1.0]:
		Build.solid(self, Vector3(x * hw, top * 0.5, 0), Vector3(0.1, top, hd * 2.0))

	Build.solid(self, Vector3(0, top, 0), Vector3(hw * 2.0, 0.2, hd * 2.0))
	finish.mount(self, sign_)
	for f in floors:
		var y := f * rise
		for z: float in [-1.0, 1.0]:
			var here := side(f) == z; var upto := y + rise if f < floors - 1 else top
			if not here: Build.solid(self, Vector3(0, (y + upto) * 0.5, z * hd), Vector3(hw * 2.0, upto - y, 0.1)); continue
			for x: float in [-1.0, 1.0]: var wide := hw - dw; Build.solid(self, Vector3(x * (dw + wide * 0.5), y + tall * 0.5, z * hd), Vector3(wide, tall, 0.1))

			Build.solid(self, Vector3(0, (y + tall + upto) * 0.5, z * hd), Vector3(hw * 2.0, upto - y - tall, 0.1))
			leaves.append(_door(self, Vector3(0, y, z * (hd - 0.05)), dw, tall))
			Build.solid(self, Vector3(0, y - 0.1, z * (hd - 0.06)), Vector3(dw * 2.0, 0.2, 0.26))      # the sill
			_button(self, Vector3(dw + 0.3, y + 1.15, z * (hd + 0.05)), z, "%s:call:%d" % [id, f + 1], "Lift", "call it", f)
	_cab(hw, hd, dw, tall, sign_); _show()

func _button(on: Node3D, p: Vector3, z: float, key: String, title: String, verb: String, f: int) -> void:
	var b := Node3D.new(); b.position = p; b.rotation.y = 0.0 if z > 0.0 else PI; on.add_child(b); finish.button(b, f, true)
	host.add_target({"id": key, "node": b, "at": Vector3(0, 0, 0.02), "reach": 2.6, "aim": 0.9, "front": true, "title": title, "text": "", "verb": verb, "act": func() -> void: host.sound("ding", b, -14.0); call_to(f)})

func _door(on: Node3D, p: Vector3, dw: float, tall: float) -> Array:
	var out := []
	for x: float in [-1.0, 1.0]: var n := Node3D.new(); n.position = p + Vector3(x * dw * 0.5, 0, 0); on.add_child(n); finish.leaf(n); n.set_meta("shut", n.position.x); n.set_meta("way", x * dw); out.append(n)
	return out

func _cab(hw: float, hd: float, dw: float, tall: float, sign_: float) -> void:
	cab = AnimatableBody3D.new(); cab.sync_to_physics = false; add_child(cab); var w := hw - 0.42; var d := hd - 0.16; var high: float = m.cab_height
	var put := func(p: Vector3, size: Vector3) -> CollisionShape3D: var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = size; c.shape = b; c.position = p; cab.add_child(c); return c
	put.call(Vector3(0, -0.1, 0), Vector3(w * 2.0, 0.2, d * 2.0 + 0.1))
	put.call(Vector3(0, high, 0), Vector3(w * 2.0, 0.2, d * 2.0))
	for x: float in [-1.0, 1.0]:
		put.call(Vector3(x * w, high * 0.5, 0), Vector3(0.1, high, d * 2.0))
		for z: float in [-1.0, 1.0]:
			var wide := w - dw
			if wide > 0.02: put.call(Vector3(x * (dw + wide * 0.5), high * 0.5, z * d), Vector3(wide, high, 0.08))
	for z: float in [-1.0, 1.0]: put.call(Vector3(0, (tall + high) * 0.5, z * d), Vector3(dw * 2.0, high - tall, 0.08)); gates[z] = _door(cab, Vector3(0, 0, z * (d + 0.02)), dw, tall); gates[z].append(put.call(Vector3(0, tall * 0.5, z * d), Vector3(dw * 2.0, tall, 0.08)))
	finish.car(cab)
	for f in floors:
		var b := Node3D.new(); b.position = Vector3(-sign_ * (w - 0.04), 0.95 + 0.24 * f, 0.0); b.rotation.y = sign_ * PI / 2; cab.add_child(b); finish.button(b, f, false); var to := f
		host.add_target({"id": "%s:go:%d" % [id, f + 1], "node": b, "at": Vector3(0, 0, 0.02), "reach": 2.3, "aim": 0.93, "front": true, "title": "Floor %d" % (f + 1), "text": "", "verb": "press", "act": func() -> void: host.sound("ding", b, -16.0); call_to(to)})
	weight = Node3D.new(); add_child(weight); finish.suspend(weight)

# ---------------------------------------------------------------- running

func call_to(f: int) -> void:
	if goal < 0 and f == level: rest = STAY * 2.0; return
	if goal != f and not f in calls: calls.append(f)

func rider() -> Vector3: return to_local(host.walker.global_position)
func inside(p: Vector3) -> bool: return absf(p.x) < float(m.half_width) - 0.3 and absf(p.z) < float(m.half_depth) + 0.05 and p.y > cab.position.y - 0.5 and p.y < cab.position.y + 2.5
## Is the visitor where the doors of this floor would close on them? Someone who leans on the wall beside the door, or on the back wall, isn't.
func _in_door() -> bool: var p := rider(); var out := p.z * side(level) - float(m.half_depth); return absf(p.x) < float(m.door_width) * 0.5 + 0.3 and out > -0.47 and out < 0.33 and absf(p.y - cab.position.y) < 1.5

func _physics_process(dt: float) -> void:
	if goal < 0:
		rest = maxf(0.0, rest - dt); var close := not calls.is_empty() and rest <= 0.0
		if _in_door() and close:
			rest = 0.4; close = false
			if host.told == "": host.tell("Step in or out: the door can't close", 1.2)
		open = move_toward(open, 0.0 if close or (calls.is_empty() and rest <= 0.0 and not inside(rider()) and rider().length() > 12.0 + cab.position.y) else 1.0, dt * 1.3)
		if close and open <= 0.0: goal = calls.pop_front(); v = 0.0
	else:
		var y := goal * rise; var left := absf(y - cab.position.y); v = minf(minf(v + HASTE * dt, float(m.speed)), sqrt(2.0 * HASTE * left) + 0.02); cab.position.y = move_toward(cab.position.y, y, v * dt)
		if absf(cab.position.y - y) < 0.0005: cab.position.y = y; level = goal; goal = -1; rest = STAY; host.sound("ding", cab, -12.0)
	_show()

var _last := Vector2(-1, -1)
func _show() -> void:
	finish.update()
	var now := Vector2(cab.position.y, open); if now == _last: return
	_last = now
	for f in floors: _slide(leaves[f], open if goal < 0 and f == level else 0.0, self, f)
	for z: float in gates: var on := goal < 0 and side(level) == z; _slide(gates[z], open if on else 0.0, null, 0); (gates[z][2] as CollisionShape3D).disabled = on and open > 0.7
	weight.position.y = (floors - 1) * rise - cab.position.y + 0.3; var tops: Array[float] = [cab.position.y + float(m.cab_height), weight.position.y + 1.6]
	for i in ropes.size(): var l := top - 0.4 - tops[i]; ropes[i].scale.y = maxf(l, 0.01); ropes[i].position.y = tops[i] + l * 0.5
	finish.slide()

## The door to the shaft has no body of its own while the cab is there; otherwise it blocks the way.
func _slide(d: Array, k: float, block_on: Node3D, f: int) -> void:
	for n: Node3D in [d[0], d[1]]: n.position.x = float(n.get_meta("shut")) + float(n.get_meta("way")) * 0.96 * smoothstep(0.0, 1.0, k)
	if block_on:
		if d.size() < 3: d.append(Build.solid(self, Vector3(0, f * rise + 1.1, side(f) * (float(m.half_depth) + 0.0)), Vector3(float(m.door_width), 2.2, 0.08)))
		var c: CollisionShape3D = (d[2] as StaticBody3D).get_child(0); if c.disabled != (k > 0.7): c.disabled = k > 0.7
