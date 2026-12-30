extends Node3D
## The glass lift. The front door (+Z) is on the ground floor, the back door (-Z) upstairs.

const Build := preload("res://kit/build.gd")
const M := "res://mall/models/"
const TOP := 4.6
const SPEED := 1.7

var host: Node3D
var cab: AnimatableBody3D
var model: Node3D                   # what one sees of it: it glides between two steps of the physics, as the walker's eyes do
var was := 0.0
var level := 0                       # where it is, or is going
var moving := false
var doors: Array = []                # per floor: [left leaf, right leaf, what blocks the way]
var open := [0.0, 0.0]               # how far each floor's door is open, 0..1

func setup(h: Node3D) -> void:
	host = h; add_child(Build.piece(M + "lift_shaft.glb", {}, Vector3(0.1, 7.9, 0.1)))
	for s: float in [-1.0, 1.0]: Build.solid(self, Vector3(s * 0.86, 4.0, 0), Vector3(0.24, 8.0, 1.96))
	for f in 2:
		var z := 0.92 if f == 0 else -0.92; var y := TOP * f
		for s: float in [-1.0, 1.0]: Build.solid(self, Vector3(s * 0.77, 4.0, z), Vector3(0.42, 8.0, 0.12))
		if f == 1: Build.solid(self, Vector3(0, TOP * 0.5 - 0.02, z), Vector3(1.96, TOP - 0.04, 0.12))
		Build.solid(self, Vector3(0, y + 2.2 + (7.9 - y - 2.2) * 0.5, z), Vector3(1.96, 7.9 - y - 2.2, 0.12))
		var pair: Array = []
		for s: float in [-1.0, 1.0]: var l := Build.piece(M + "lift_door.glb", {}, Vector3(0.56, 2.15, 0.05)); Build.moves(l); l.position = Vector3(s * 0.28, y + 0.008, z * 0.946); add_child(l); pair.append(l)
		pair.append(Build.solid(self, Vector3(0, y + 1.1, z), Vector3(1.12, 2.2, 0.1))); doors.append(pair)
	cab = AnimatableBody3D.new(); Build.moves(cab); var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.7, 0.2, 1.9); c.shape = b; c.position.y = -0.1; cab.add_child(c); var roof := CollisionShape3D.new(); var rb := BoxShape3D.new(); rb.size = Vector3(1.6, 0.12, 1.6); roof.shape = rb; roof.position.y = 2.35; cab.add_child(roof); model = Build.piece(M + "lift_cab.glb", {}, Vector3(1.6, 0.05, 1.6)); model.position.y = 0.008; cab.add_child(model)      # its floor lies on the hall's, level with the tiles upstairs
	add_child(cab)
	for f in 2: host.add_target({"id": "lift%d" % f, "node": self, "at": Vector3(0.0, TOP * f + 1.4, 1.0 if f == 0 else -1.0), "reach": 2.8, "around": 1.7, "title": "Lift", "text": "", "verb": "call it", "act": at_door.bind(f)})
	host.add_target({"id": "lift", "node": cab, "at": Vector3(0, 1.5, 0), "reach": 0.0, "around": 1.35, "title": "Lift", "text": "", "verb": "go up", "act": ride})

func call_to(f: int) -> void:
	if not moving and level != f: level = f; moving = true

## E at a door: calls the lift, or steps in when it is already there.
func at_door(f: int) -> void:
	if level != f: call_to(f)
	elif open[f] > 0.5: var into := to_global(Vector3(0, TOP * f + 0.05, 0)); host.blink(func() -> void: host.walker.place(into, global_rotation.y + (PI if f == 0 else 0.0)))

func ride() -> void: call_to(1 - level)

func _process(_dt: float) -> void: if moving: model.position.y = 0.008 + (was - cab.position.y) * (1.0 - Engine.get_physics_interpolation_fraction())

func _physics_process(dt: float) -> void:
	was = cab.position.y
	var goal := TOP * level; var there := absf(cab.position.y - goal) < 0.002
	for f in 2:
		var want := 1.0 if there and f == level else 0.0; open[f] = move_toward(open[f], want, dt * 1.5)
		var k: float = smoothstep(0.0, 1.0, open[f]); doors[f][0].position.x = -0.28 - 0.5 * k; doors[f][1].position.x = 0.28 + 0.5 * k
		(doors[f][2] as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED if open[f] > 0.55 else Node.PROCESS_MODE_INHERIT; (doors[f][2].get_child(0) as CollisionShape3D).disabled = open[f] > 0.55
	if there: moving = false; model.position.y = 0.008
	elif open[0] <= 0.0 and open[1] <= 0.0:
		var left := absf(goal - cab.position.y); var v := minf(SPEED, minf(0.25 + left * 1.6, 0.25 + (TOP - left) * 1.6))      # eases in and out
		cab.position.y = move_toward(cab.position.y, goal, v * dt)
	for t in host.targets:       # what the prompts say depends on where the cab is
		if t.id == "lift": t.verb = "" if moving else "go down" if level == 1 else "go up"
		elif t.id == "lift0" or t.id == "lift1": var f := int(str(t.id)[4]); var inside_ := cab.to_local(host.walker.global_position); var in_cab := absf(inside_.x) < 0.8 and absf(inside_.z) < 0.85; t.reach = 0.0 if in_cab else 2.8; t.around = 0.0 if in_cab else 1.7; t.verb = "" if moving else "step in" if level == f else "call it"; t.text = "On its way" if moving else ""
