extends Node
## Walks by itself, for the tests: a list of things to do, one after the other, holding the same keys a visitor would.
##   ["to", x, z]            walk there, looking where it goes; a fourth part "back" walks backwards, "run" runs
##   ["wait", s]             stand still
##   ["ride"]                stand still until nothing carries it any more
##   ["keys", bits, s]       hold these keys                       ["jump"]
##   ["press", id]           look at a target and use it           ["floor", y, s]  wait until its feet are that high, s seconds at most
##   ["put", x, y, z, yaw]   start there                           ["note", text]   what the next lines are about
##   ["free"]                is there a way out of here?
##   ["height", y] ["near", x, z, r] ["smooth", v]                 checks
## Then report() says how it went: where it got stuck, and how smooth the way was.

var host: Node3D
var todo: Array = []
var at := 0
var clock := 0.0
var lost := 0.0                       # how long it has made no progress
var best := INF
var log_: Array = []
var stage := ""
var rough := 0.0                      # the hardest jolt of the eyes, up or down: change of speed from one step of the physics to the next, m/s
var rough_at := Vector3.ZERO
var off := 0                          # steps of the physics without a floor
var ticks := 0
var trail: Array = []
var _eye := INF
var _rise := INF
var still_ := 0.0

func setup(h: Node3D) -> void: host = h; process_physics_priority = 10
func begin(list: Array) -> void: todo = list; at = 0; log_ = []; trail = []; _reset(); _fresh()
func _fresh() -> void: rough = 0.0; off = 0; ticks = 0; _eye = INF; _rise = INF
func _reset() -> void: clock = 0.0; lost = 0.0; best = INF
func done() -> bool: return at >= todo.size()
func report() -> Dictionary: var p: Vector3 = host.walker.global_position; return {"done": done(), "at": at, "of": todo.size(), "log": log_, "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "stage": stage, "trail": trail}
func say(ok: bool, what: String) -> void:
	log_.append(["ok" if ok else "FAIL", stage, what])
	if host.js == null: print("%s  %s: %s" % ["ok  " if ok else "FAIL", stage, what])
func next() -> void:
	at += 1; _reset(); host.walker.test_keys = 0
	if done(): host.walker.test_keys = -1

func _measure(p: Vector3, w: CharacterBody3D, dt: float) -> void:
	ticks += 1; var eye: float = p.y + w._eye
	if not w.is_on_floor(): off += 1
	if _eye < INF:
		var v := (eye - _eye) / dt
		if _rise < INF and absf(v - _rise) > rough: rough = absf(v - _rise); rough_at = p
		_rise = v
	_eye = eye
	if ticks % 30 == 0: trail.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)])

func _physics_process(dt: float) -> void:
	if done(): return
	var w: CharacterBody3D = host.walker; var c: Array = todo[at]; clock += dt; var p := w.global_position; _measure(p, w, dt)
	match str(c[0]):
		"note": stage = str(c[1]); _fresh(); next()
		"put": w.place(Vector3(c[1], c[2], c[3]), c[4]); next(); _fresh()
		"to":
			var d := Vector2(float(c[1]) - p.x, float(c[2]) - p.z); var how := str(c[3]) if c.size() > 3 else ""
			if d.length() < 0.22: next(); return
			w.yaw = atan2(-d.x, -d.y) + (PI if how == "back" else 0.0); w.test_keys = 2 if how == "back" else 17 if how == "run" else 1
			if d.length() < best - 0.03: best = d.length(); lost = 0.0
			else: lost += dt
			if lost > 4.0: say(false, "stuck at %.2f %.2f %.2f on the way to %.1f %.1f" % [p.x, p.y, p.z, c[1], c[2]]); next()
		"wait": w.test_keys = 0; if clock > float(c[1]): next()
		"keys": w.test_keys = int(c[1]); if clock > float(c[2]): next()
		"jump": w.jump(); next()
		"press": _press(str(c[1]), w)
		"floor":
			w.test_keys = 0
			if absf(p.y - float(c[1])) < 0.06 and clock > 1.0 and w.is_on_floor() and absf(_rise) < 0.02: next()
			elif clock > float(c[2]): say(false, "still at %.2f after %d s, not at %.1f" % [p.y, c[2], c[1]]); next()
		"ride":
			w.test_keys = 0
			still_ = 0.0 if w.ridden else still_ + dt
			if clock > 1.0 and still_ > 0.25 or clock > 40.0: say(clock <= 40.0, "%.1f s, now at %.2f %.2f %.2f" % [clock, p.x, p.y, p.z]); next()
		"free": _free(p, w)
		"says": say(str(c[1]) in host._sub.text and host._sub.is_visible_in_tree(), "on the screen: \"%s\"" % host._sub.text.replace("\n", " / ")); next()
		"door": _door(int(c[1]), p)
		"fresh": next(); _fresh()
		"height": say(absf(p.y - float(c[1])) < 0.12, "feet at %.2f, expected %.2f" % [p.y, c[1]]); next()
		"near": say(Vector2(p.x - float(c[1]), p.z - float(c[2])).length() < float(c[3]), "at %.2f %.2f, expected %.2f %.2f" % [p.x, p.z, c[1], c[2]]); next()
		"smooth": say(rough < float(c[1]), "hardest jolt %.2f m/s at %.1f %.1f %.1f, %d of %d steps without a floor" % [rough, rough_at.x, rough_at.y, rough_at.z, off, ticks]); next()

## Is this a place one can leave? Tries eight directions, two seconds each at most, until one leads somewhere.
func _free(p: Vector3, w: CharacterBody3D) -> void:
	if clock <= dt_(): _from = p; _way = 0
	if Vector2(p.x - _from.x, p.z - _from.z).length() > 1.3 and w.is_on_floor(): say(true, "landed at %.1f %.1f %.1f and walked away" % [_from.x, _from.y, _from.z]); next(); return
	if _way > 7: say(false, "caught at %.2f %.2f %.2f" % [_from.x, _from.y, _from.z]); next(); return
	w.yaw = _way * TAU / 8.0; w.test_keys = 1
	if clock > (_way + 1) * 1.5: _way += 1
## The lift was asked to go, and the visitor stands still somewhere near its door: either it goes and its doors touch nobody, or it waits and says why.
func _door(n: int, p: Vector3) -> void:
	var l: Node3D = host.hall.lifts[n]; host.walker.test_keys = 0; var out := absf(l.rider().z) - float(l.m.half_depth); var told: bool = "door can't close" in host._sub.text
	if clock == 0.0 or not told and l.goal < 0 and clock < 12.0: return
	if told: say(l.open > 0.9, "%.2f m from the shaft's door: it waits and says so" % out); next(); return
	if l.goal < 0: say(false, "%.2f m from the shaft's door: it neither goes nor says why, door open %.1f" % [out, l.open]); next(); return
	say(out < -0.44 or out > 0.32, "%.2f m from the shaft's door: it goes" % out); next()
var _from := Vector3.ZERO
var _way := 0
func dt_() -> float: return get_physics_process_delta_time() * 1.5

func _press(id: String, w: CharacterBody3D) -> void:
	var t := {}
	for x: Dictionary in host.targets: if x.get("id", "") == id: t = x
	if t.is_empty(): say(false, "there is no %s" % id); next(); return
	var to: Vector3 = (t.node as Node3D).to_global(t.at) - w.cam.global_position; w.yaw = atan2(-to.x, -to.z); w.pitch = atan2(to.y, Vector2(to.x, to.z).length()); w.test_keys = 0
	if clock < 0.5: return
	host._pick()
	if host.target.get("id", "") != id and clock < 3.0: return      # a slow picture: the view hasn't turned yet
	if host.target.get("id", "") != id: say(false, "%s can't be reached: %s" % [id, host.target.get("id", "nothing")])
	host.use(); w.pitch = 0.0; next()
