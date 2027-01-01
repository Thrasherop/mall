extends Node3D
## The 120 lockers: walk up to one, press E, say the code word in the page's box, and its door opens. Its frame is the shop's tile.
## The doors are drawn already (`doors`: the MultiMesh from look_rooms.gd); this turns them, and shows the inside of an open one.
## The page (site/shared/locker-room.js) asks the storage. It gets js.locker(json) and answers through js.onLocker(json); what they say is
## listed there. A thing changes hands only when the storage has said yes. Until then the hands are tied, see ties().

const PLACES := "res://parts/lockers/placements.json"
const WIDE := 0.392
const HIGH := 0.472
const REACH := 2.0                   # how far one can be from a door
const AWAY := 2.8                    # walking off this far closes it
const ASK_AGAIN := 8.0               # seconds between looks at which are taken, while someone is in the shop

var host: Node3D
var things: Node
var doors: MultiMesh
var banks: Array[Transform3D] = []
var hinges: Array[Transform3D] = []
var columns: Array = []              # left edges of the doors in a bank, and their lower edges
var rows: Array = []
var on := false                      # is there a storage?
var why := "One moment…"             # if not: what to say
var count := 120
var taken := {}
var opened := 0                      # the number of the open locker, or 0
var inside: Array = []               # what is in it: {id, kind, variant}
var room := 12
var moving := {}                     # a thing on its way: {do, held | from, unsure}
var swings := {}                     # number -> how far its door is open, 0 to 1
var boxes := {}                      # number -> what is seen behind an open door
var shown: Array = []                # the things in the open one: {item, node, mid}
var _spot := Node3D.new()
var _t: Dictionary
var _at := 0                         # the door that is looked at
var heard := false                   # has the page said anything yet?
var _since := INF
var _cb: JavaScriptObject

func setup(h: Node3D, t: Node, mm: MultiMesh) -> void:
	host = h; things = t; doors = mm; var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLACES))
	for b: Dictionary in d.banks: banks.append(Transform3D(Basis(Vector3.UP, b.yaw), Vector3(b.xyz[0], b.xyz[1], b.xyz[2])))
	for b in banks: for p: Array in d.hinges: hinges.append(b * Transform3D(Basis.IDENTITY, Vector3(p[0], p[1], p[2])))
	for p: Array in d.hinges: if not columns.has(p[0]): columns.append(p[0])
	for p: Array in d.hinges: if not rows.has(p[1]): rows.append(p[1])
	add_child(_spot); _spot.visible = false; _t = {"id": "locker", "node": _spot, "at": Vector3.ZERO, "reach": REACH + 0.2, "title": "", "text": "", "verb": "", "act": _use}; host.add_target(_t)
	if host.js: _cb = JavaScriptBridge.create_callback(_said); host.js.onLocker = _cb

func _ask(d: Dictionary) -> void: if host.js: host.js.locker(JSON.stringify(d))

# ---------------------------------------------------------------- which door, and what E does there

## The door in the middle of the view: [number, where on it], or [0].
func _aimed() -> Array:
	var cam: Transform3D = global_transform.affine_inverse() * (host.walker.cam as Camera3D).global_transform; var best := REACH; var out := [0]
	for b in banks.size():
		var back := banks[b].affine_inverse(); var o := back * cam.origin; var d := back.basis * -cam.basis.z
		if o.z <= 0.0 or d.z > -0.02: continue
		var far := -o.z / d.z; if far > best: continue
		var p := o + d * far
		for r in rows.size(): for c in columns.size(): if p.x >= columns[c] and p.x <= columns[c] + WIDE and p.y >= rows[r] and p.y <= rows[r] + HIGH: best = far; out = [b * 20 + r * columns.size() + c + 1, banks[b] * p]
	return out

func _process(dt: float) -> void:
	for n: int in swings.keys(): _swing(n, move_toward(swings[n], 1.0 if n == opened else 0.0, dt / 0.45))
	var me: Vector3 = global_transform.affine_inverse() * host.walker.global_position; var here := me.z < 1.5 and me.z > -11.0 and absf(me.x) < 9.0 and absf(me.y) < 3.0
	if opened > 0 and moving.is_empty() and Vector2(me.x - hinges[opened - 1].origin.x, me.z - hinges[opened - 1].origin.z).length() > AWAY: shut()
	_since += dt; if not here: _spot.visible = false; _since = maxf(_since, ASK_AGAIN - 0.5); return
	if _since > (ASK_AGAIN if heard else 1.0): _since = 0.0; _ask({"do": "near"})
	var a := _aimed(); _at = a[0]; _spot.visible = _at > 0; if _at == 0: return
	_spot.position = a[1]; var o := _offer(); for k: String in o: _t[k] = o[k]

func _offer() -> Dictionary:
	var title := "Locker %d" % _at; var held: Dictionary = host.held; var o := {"id": "locker:%d" % _at, "title": title, "text": "", "verb": "", "act": _use}
	if not moving.is_empty(): o.text = "One moment…" if not moving.unsure else "No answer yet. Still trying…"; return o
	if opened != _at:
		if not on: o.text = why; return o
		if _at > count: o.text = "Not in use."; return o
		o.text = "Taken" if taken.has(_at) else "Free"; o.verb = "open it" if taken.has(_at) else "make it yours"; return o
	o.text = "%d of %d things" % [inside.size(), room] if not inside.is_empty() else "Empty"
	if not held.is_empty():
		if not held.has("drop"): o.text = "That can't go into a locker."; o.verb = "close it"; o.act = shut
		elif inside.size() >= room: o.text = "It's full: %d things fit in." % room; o.verb = "close it"; o.act = shut
		else: o.verb = "put it in"; o.act = _put
		return o
	var i := _looked_at(); if i < 0: o.verb = "close it"; o.act = shut; return o
	o.id += ":" + str(shown[i].item.id); o.title = things.title(str(shown[i].item.kind)); o.text = title; o.verb = "take it out"; o.act = _take.bind(i); return o

## The thing in the open locker that is nearest to the middle of the view.
func _looked_at() -> int:
	var cam: Camera3D = host.walker.cam; var fwd := -cam.global_basis.z; var best := 0.07; var out := -1
	for i in shown.size():
		var to: Vector3 = (boxes[opened] as Node3D).to_global(shown[i].mid) - cam.global_position; var side := (to - fwd * to.dot(fwd)).length()
		if side < best: best = side; out = i
	return out

func _use() -> void: if on and _at > 0 and _at <= count and _at != opened: shut(); _ask({"do": "ask", "number": _at})
func _put() -> void:
	var w: Dictionary = host.held.drop; moving = {"do": "put", "held": host.held, "unsure": false}; _ask({"do": "put", "kind": w.kind, "variant": int(w.variant)})
func _take(i: int) -> void: moving = {"do": "take", "from": (shown[i].node as Node3D).global_transform, "unsure": false}; _ask({"do": "take", "id": shown[i].item.id})
func shut() -> void:
	if opened == 0 or not moving.is_empty(): return
	opened = 0; inside = []; shown = []; _ask({"do": "shut"}); host.sound("swish", _spot, -20.0)

## While a thing is on its way nobody knows yet whose it is: the hand can do nothing else with it. True if this key was for that.
func ties(what: String) -> bool:
	if moving.is_empty() or not what in ["use", "away", "drop"]: return false
	if moving.unsure: host.tell("The locker hasn't answered yet, so nobody knows where it is. Still trying…")
	return true

# ---------------------------------------------------------------- the storage said something

func _said(a: Array) -> void: var d: Variant = JSON.parse_string(str(a[0])); if d is Dictionary: hear(d)
func hear(d: Dictionary) -> void:
	match str(d.do):
		"state":
			heard = true; on = d.on; why = str(d.get("message", "")); if on: count = int(d.count); taken = {}; for n: float in d.taken: taken[int(n)] = true
		"open":
			opened = int(d.number); taken[opened] = true; room = int(d.room); _fill(d.things); swings[opened] = swings.get(opened, 0.0); host.sound("clunk", _spot, -14.0)
			if d.fresh: host.tell("Locker %d is yours now. Remember your code word." % opened, 6.0)
		"things": if int(d.number) == opened and moving.is_empty(): _fill(d.things)
		"unsure": if not moving.is_empty(): moving.unsure = true; host.tell("The locker isn't answering. Still trying…", 6.0)
		"moved": _moved(d)
		"shut":
			moving = {}; opened = 0; inside = []; shown = []; host.tell(str(d.message), 6.0)
		"say": host.tell(str(d.message), 6.0)

func _moved(d: Dictionary) -> void:
	if moving.is_empty(): return
	var was := moving; moving = {}
	if d.ok and was.do == "put": if is_same(host.held, was.held): things.gone(host.held)
	if d.ok and was.do == "take": things.into_hand(str(d.thing.kind), int(d.thing.variant), was.from)
	if d.ok: host.sound("clunk", _spot, -20.0)
	else: host.tell(str(d.message), 6.0)
	if d.has("things") and opened > 0: _fill(d.things)
	host.say()

# ---------------------------------------------------------------- what one sees

func _swing(n: int, k: float) -> void:
	if swings[n] == k and boxes.has(n): return
	swings[n] = k; doors.set_instance_transform(n - 1, hinges[n - 1] * Transform3D(Basis(Vector3.UP, -PI * 0.5 * smoothstep(0.0, 1.0, k)), Vector3.ZERO))
	if k > 0.0 and not boxes.has(n): _box(n)
	elif k <= 0.0 and n != opened: swings.erase(n); if boxes.has(n): boxes[n].queue_free(); boxes.erase(n)

func _box(n: int) -> void:
	var b := Node3D.new(); add_child(b); b.transform = hinges[n - 1]; var l: Node3D = things.model("liner"); b.add_child(l); boxes[n] = b

func _fill(list: Array) -> void:
	inside = list; if not boxes.has(opened): _box(opened)
	for s: Dictionary in shown: if is_instance_valid(s.node): s.node.queue_free()
	shown = []; var at := _arrange(list)
	for i in list.size():
		var it: Dictionary = list[i]; var n: Node3D = things.make(str(it.kind), int(it.variant)); boxes[opened].add_child(n); var s: AABB = things.size(n); var p: Transform3D = at[i]
		if it.kind != "umbrella": var k := minf(1.0, minf(0.064 / maxf(s.size.x, 0.01), 0.125 / maxf(s.size.y, 0.01))); p = p.translated_local(-Vector3(s.get_center().x, s.position.y, s.get_center().z) * k).scaled_local(Vector3.ONE * k)
		n.transform = p; shown.append({"item": it, "node": n, "mid": p * s.get_center()})

## A place for every thing: cans and small things on the shelf, prizes on the step below, umbrellas lying in front and then on top.
func _arrange(list: Array) -> Array:
	var shelf := []; var step := []; for z: float in [-0.143, -0.213]: for k in 6: shelf.append(Vector3(0.046 + 0.06 * k, 0.215, z))
	for z: float in [-0.222, -0.302]: for k in 5: step.append(Vector3(0.052 + 0.072 * k, 0.081, z))
	var shelf_used := false; var step_used := false; var out := []; out.resize(list.size())
	for i in list.size():
		if list[i].kind == "umbrella": continue
		var first := step if list[i].kind == "prize" else shelf; var q: Array = first if not first.is_empty() else shelf
		if is_same(q, shelf): shelf_used = true
		else: step_used = true
		out[i] = Transform3D(Basis.IDENTITY, q.pop_front())
	var flat := []; if not step_used: flat.append_array([Vector2(0.109, -0.222), Vector2(0.166, -0.222)])
	for y: float in ([0.368, 0.425] if shelf_used else [0.243, 0.3, 0.357]): for z: float in [-0.11, -0.17, -0.23]: flat.append(Vector2(y, z))
	var front := [Vector2(0.036, -0.105), Vector2(0.093, -0.105), Vector2(0.15, -0.105)]; flat = [front[0]] + flat + [front[1], front[2]] if step_used else front + flat      # a pile in front would hide the prizes
	flat.append_array([Vector2(0.065, -0.155), Vector2(0.122, -0.155)])
	for i in list.size(): if out[i] == null: var f: Vector2 = flat.pop_front() if not flat.is_empty() else Vector2(0.036, -0.105); out[i] = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.196 - 0.1205, f.x, f.y))
	return out

func report() -> Dictionary: return {"on": on, "why": why, "taken": taken.keys(), "opened": opened, "inside": inside.map(func(i: Dictionary) -> String: return str(i.kind)), "moving": moving.get("do", ""), "unsure": moving.get("unsure", false), "swings": swings, "at": _at, "boxes": boxes.size()}
## For the tests and for the page: where to stand to look at a door, in the world: [where, which way].
func before(n: int) -> Array: var h := global_transform * hinges[n - 1]; return [h * Vector3(0.196, 0, 1.0), h.basis.get_euler().y, h * Vector3(0.196, 0.236, 0)]
