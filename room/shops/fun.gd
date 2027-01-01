extends Node3D
## The arcade's things to play with that aren't computer games: the drinks machine, the hoops and the claw. Each hangs below its own machine.

const Build := preload("res://kit/build.gd")
const Lane := preload("res://shops/lane.gd")
const G := 9.8
const HOOP := Lane.HOOP             # the middle of the ring, in the machine's space
const BALL := 0.12
const ROUND := 45.0                  # seconds, from the first throw
const HOLD := Transform3D(Basis.IDENTITY, Vector3(0.05, -0.23, -0.42))

var host: Node3D
var parts := {}
var rest := {}
var kind := ""
# hoops
var fly := false
var v := Vector3.ZERO
var floor_y := 0.0
var old := 0.0
var since := 0.0
var lane: RefCounted                 # the numbers over the ring
var left := 0.0                      # seconds of this round; 0 while nobody plays
var count := 0
# claw
var stage := ""                      # "", sweep, down, up, home
var t := 0.0
var down := 0.0
var prize: Node3D

func setup(h: Node3D, what: String, machine: Node3D) -> void:
	host = h; kind = what
	for n: Node3D in machine.find_children("*", "Node3D", true, false): parts[str(n.name)] = n; rest[str(n.name)] = n.transform
	for k: String in parts: if k in ["can", "ball"] or k.begins_with("claw_") or k.begins_with("prize_"): Build.moves(parts[k])
	match kind:
		"soda": host.add_target({"id": "soda", "node": self, "at": Vector3(0, 1.2, 0.42), "reach": 2.3, "title": "Drinks", "text": "Ice cold, and free today.", "verb": "get a can", "empty_hand": true, "act": _can}); _makes("can", ["can"])
		"hoops": host.add_target({"id": "hoops", "node": self, "at": Vector3(0, 1.1, 0.3), "reach": 2.3, "title": "Hoops", "text": "As many baskets as you can in %d seconds. Your first throw starts the clock." % int(ROUND), "verb": "take the ball", "act": _ball, "takes": ["ball"], "take_verb": "throw", "take_act": _throw}); lane = Lane.new(); lane.bind(machine); for d: Node3D in lane.screens: Build.moves(d)
		"claw": host.add_target({"id": "claw", "node": self, "at": Vector3(0, 1.15, 0.4), "reach": 2.3, "title": "The claw", "text": "", "verb": "play", "act": _claw}); _makes("prize", range(1, 7).map(func(i: int) -> String: return "prize_%d" % i))

## Tells the mall how to make one more of these, for things that other visitors put down on the floor (kit/host.gd, makers).
func _makes(what: String, names: Array) -> void:
	if not "makers" in host: return
	var like: Array = names.map(func(n: String) -> Node3D: return (parts[n] as Node3D).duplicate() if parts.has(n) else null)
	host.makers[what] = func(variant: int) -> Node3D: return (like[variant - 1] as Node3D).duplicate() if variant >= 1 and variant <= like.size() and like[variant - 1] else null
	tree_exiting.connect(func() -> void: host.makers.erase(what); for n: Node3D in like: if n: n.free())

# ---------------------------------------------------------------- a can: three sips, then the bin

func _can() -> void:
	var can: Node3D = parts.get("can"); if can == null: return
	if host.walker.cam.is_ancestor_of(can): host.tell("You have one."); return
	var left := [3]; var thing := {"id": "can", "kind": "can", "node": can, "title": "Can", "verb": "drink", "back": false, "size": 0.6, "pose": Transform3D(Basis.from_euler(Vector3(0.25, 0.4, PI / 2)), Vector3(0.2, -0.17, -0.42)), "spent": _again, "drop": {"kind": "can", "variant": 1}}
	thing["act"] = func() -> void:
		left[0] -= 1; host.sound("sip", can); var up := can.transform; var tw := create_tween(); tw.tween_property(can, "transform", Transform3D(Basis.from_euler(Vector3(1.1, 0.2, PI / 2)).scaled(Vector3.ONE * 0.6), Vector3(0.05, -0.1, -0.3)), 0.25); tw.tween_interval(0.35); tw.tween_property(can, "transform", up, 0.25)
		if left[0] <= 0: thing.verb = ""; thing.title = "Empty can"; host.tell("Empty. There are bins in the mall."); host.held.merge(thing, true); host.say()
	if can.get_child_count() == 0 and not can is MeshInstance3D: return
	host.sound("clunk", self)
	if not host.take(thing): return

func _again(n: Node3D) -> void: n.get_parent().remove_child(n); (parts.soda as Node3D).get_parent().add_child(n); n.transform = rest.can; n.visible = true

# ---------------------------------------------------------------- hoops

func _ball() -> void:
	var b: Node3D = parts.get("ball"); if b == null or fly: return
	host.take({"id": "ball", "kind": "ball", "node": b, "title": "Ball", "verb": "throw", "act": _throw, "back": false, "away": "put it back", "size": 0.5, "pose": HOLD})

## Looking at the ring is a perfect throw; looking beside it goes beside it by just as much.
func _throw() -> void:
	var cam: Camera3D = host.walker.cam; var b: Node3D = host.let_go(); if b == null: return
	b.reparent(self, true); b.scale = Vector3.ONE; host.sound("swish", b, -14.0); var from := to_local(cam.global_position + cam.global_basis * Vector3(0, -0.12, -0.5)); var near := _wall(to_local(cam.global_position), from); if not near.is_empty(): from = near.at
	b.position = from
	var look := (global_basis.inverse() * -cam.global_basis.z).normalized(); var ring := HOOP - to_local(cam.global_position); var d := ring.length(); v = look * 6.5 + Vector3(0, 1.6, 0)
	if look.dot(ring.normalized()) > 0.88 and d < 6.0:
		var goal := to_local(cam.global_position) + look * d; goal.y = HOOP.y + (goal.y - HOOP.y) * 0.5; var flight := 0.55 + 0.16 * d; v = (goal - from) / flight + Vector3(0, 0.5 * G * flight, 0)
	if left <= 0.0: left = ROUND; count = 0; _numbers()
	fly = true; since = 0.0; old = from.y; floor_y = to_local(host.walker.global_position).y

## The first thing in the way between two places in the machine's space: where the ball stops, and which way it is thrown back. The
## machine itself doesn't count, its ring and board are worked out below.
func _wall(from: Vector3, to: Vector3) -> Dictionary:
	var a := to_global(from); var way := to_global(to) - a; if way.length() < 0.0001: return {}
	var not_these: Array[RID] = [host.walker.get_rid()]; for n: Node in get_parent().get_children(): if n is StaticBody3D: not_these.append((n as StaticBody3D).get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + way + way.normalized() * BALL, 0xFFFFFFFF, not_these)); if hit.is_empty(): return {}
	var at: Vector3 = hit.position + hit.normal * BALL; if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, at, 0xFFFFFFFF, not_these)).is_empty(): at = a      # in a corner, away from one wall can be through the other
	return {"at": to_local(at), "out": (global_basis.inverse() * hit.normal).normalized()}

func _bounce(b: Node3D, dt: float) -> void:
	since += dt; old = b.position.y; v.y -= G * dt; var stop := _wall(b.position, b.position + v * dt)
	if stop.is_empty(): b.position += v * dt
	else:
		b.position = stop.at; if v.length() > 1.2: host.sound("thud", b, -14.0)
		v = v.bounce(stop.out) * 0.55
	b.rotate_x(dt * 6.0); var p := b.position; var in_it: bool = Lane.inside(p)
	if v.y < 0.0 and old >= HOOP.y and p.y < HOOP.y:
		var off := Vector2(p.x - HOOP.x, p.z - HOOP.z).length()
		if off < 0.15: count += 1; _numbers(); host.sound("win", b, -12.0); v = Vector3(0, -1.2, 0.1); b.position.x = HOOP.x + (p.x - HOOP.x) * 0.3
		elif off < 0.34: v = Vector3((p.x - HOOP.x) * 6.0, 1.4, (p.z - HOOP.z) * 6.0 + 0.6); host.sound("thud", b, -14.0)
	if Lane.board_hit(p) and v.z < 0.0: v.z *= -0.45; v.x *= 0.7; host.sound("thud", b, -14.0)
	var ground: float = Lane.support_y(p.z) if in_it else floor_y + BALL
	if p.y < ground and v.y < 0.0: b.position.y = ground; v = Vector3(v.x * 0.6, -v.y * 0.5, v.z * 0.6 + (0.9 if in_it else 0.0)); if absf(v.y) > 0.8: host.sound("thud", b, -12.0)
	if in_it: var w: float = Lane.half_width(b.position); b.position.x = clampf(b.position.x, -w, w)
	if since > Lane.RETURN_LIMIT or Lane.caught(p):
		fly = false; var far: bool = not Lane.caught(p) and b.position.distance_to(HOOP) > 1.6; b.reparent((parts.hoops as Node3D).get_parent(), true); var t := create_tween()
		if far: t.tween_property(b, "scale", Vector3.ONE * 0.01, 0.2); t.tween_callback(func() -> void: b.transform = rest.ball; b.scale = Vector3.ONE * 0.01); t.tween_property(b, "scale", (rest.ball as Transform3D).basis.get_scale(), 0.2)      # not in a straight line: there may be a wall in between
		else: t.tween_property(b, "transform", rest.ball, 0.4).set_trans(Tween.TRANS_CUBIC)
func _numbers() -> void: lane.set_values(ceili(left) if left > 0.0 else -1, count)

## The clock. What is in the air when it runs out still counts; then the page may have a table for it (scores.json, "hoops").
func _clock(dt: float) -> void:
	if left <= 0.0: return
	var was := ceili(left); left = maxf(left - dt, 0.0 if not fly else 0.001)
	if ceili(left) != was: _numbers(); if left < 5.5 and left > 0.5: host.sound("tick", self, -16.0)
	if left > 0.0: return
	_numbers(); host.sound("win" if count > 0 else "clunk", self, -12.0); host.tell("Time! %s" % ("No baskets this time." if count == 0 else "1 basket." if count == 1 else "%d baskets." % count), 6.0)
	if count > 0 and host.js and host.js.scored != null: host.js.scored("hoops", count)

# ---------------------------------------------------------------- the claw

func _claw() -> void:
	var o := _mine()
	match stage:
		"": stage = "sweep"; t = 0.0; host.sound("whirr", self, -12.0); o.verb = "drop it"; o.text = "Wait until it hangs over something."; host.say()
		"sweep": stage = "down"; o.verb = ""; o.text = ""; host.say()

func _mine() -> Dictionary:
	for q: Dictionary in host.targets: if q.id == "claw" and q.node == self: return q
	return {}

func _at(x: float, z: float) -> void:
	var y: float = rest.claw_hand.origin.y - down
	parts.claw_rail.position.z = z; parts.claw_trolley.position.x = x; parts.claw_trolley.position.z = z; parts.claw_hand.position = Vector3(x, y, z)
	parts.claw_cable.position = Vector3(x, rest.claw_cable.origin.y, z); parts.claw_cable.scale.y = (rest.claw_cable.origin.y - y) / maxf(rest.claw_cable.origin.y - rest.claw_hand.origin.y, 0.01)
	if prize: prize.position = Vector3(x, y - 0.3, z)

func _process(dt: float) -> void:
	if fly and parts.has("ball"): _bounce(parts.ball, minf(dt, 0.03))
	_clock(dt)
	if stage == "" or not is_visible_in_tree(): return
	var h: Vector3 = parts.claw_hand.position; t += dt
	match stage:
		"sweep": _at(0.24 * sin(t * 1.15), -0.03 + 0.11 * sin(t * 0.83)); if t > 45.0: stage = "home"
		"down":
			down = minf(down + dt * 0.32, 0.2); _at(h.x, h.z)
			if down >= 0.2: stage = "up"; parts.claw_hand.scale = Vector3(0.72, 1.0, 0.72); host.sound("clunk", self, -14.0); prize = _under(h)
		"up": down = maxf(down - dt * 0.28, 0.0); _at(h.x, h.z); if down <= 0.0: stage = "home"
		"home":
			var to := Vector2(rest.claw_hand.origin.x, rest.claw_hand.origin.z); var now := Vector2(h.x, h.z).move_toward(to, dt * 0.35); _at(now.x, now.y)
			if now.distance_to(to) < 0.002: _end()

## A prize is won when the claw hung well over it.
func _under(h: Vector3) -> Node3D:
	var best: Node3D = null; var near := 0.095
	for i in range(1, 7):
		var p: Node3D = parts.get("prize_%d" % i); if p == null or p.get_parent() != (parts.claw as Node3D).get_parent(): continue
		var d := Vector2(p.position.x - h.x, p.position.z - h.z).length(); if d < near: near = d; best = p
	return best

func _end() -> void:
	stage = ""; down = 0.0; parts.claw_hand.scale = Vector3.ONE; var o := _mine(); o.verb = "play"; o.text = ""; var p := prize; prize = null
	if p == null: host.tell("Nothing. So close!"); host.say(); return
	var home: Transform3D = rest[str(p.name)]; host.sound("win", self); p.transform = home
	if not host.held.is_empty(): host.tell("You won, but your hands are full. It goes back in."); return
	host.tell("You won it!"); host.take({"id": "prize", "kind": "prize", "drop": {"kind": "prize", "variant": int(str(p.name).get_slice("_", 1))}, "node": p, "title": "Your prize", "verb": "squeeze it", "act": func() -> void: host.sound("puff", p); var s := p.scale; var tw := create_tween(); tw.tween_property(p, "scale", Vector3(s.x * 1.2, s.y * 0.75, s.z * 1.2), 0.08); tw.tween_property(p, "scale", s, 0.18), "size": 0.7, "pose": Transform3D(Basis.from_euler(Vector3(0.1, 0.2, 0)), Vector3(0.18, -0.17, -0.42)), "back": false})
