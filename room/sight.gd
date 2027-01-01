extends RefCounted
## What can be seen from where. Nothing of the building may be hidden by any other rule than this one, so that no place is forgotten:
##   in the hall one may see into every shop. In a shop one sees that shop, and through its openings the hall and the shops across.
## It looks at the plan from above only, so it may say yes too often, never no by mistake. tests/seen.mjs checks it from everywhere one can stand.

const WIDER := 0.35                   # metres to both sides of every opening one looks at
var m: Node3D
var places := {}                      # "gallery 1" -> {areas: [polygon], openings: [[from, to]], low, high}
var parts := {}                       # what is hidden or shown by this: node -> is it to be seen?
var counted := false                  # true in the test: then this only says what it would do
var _eye := Vector3(INF, 0, 0)
var _in := "hall"

static func _v(a: Array) -> Vector2: return Vector2(a[0], a[1])

func setup(mall: Node3D) -> void:
	m = mall
	for f in range(1, m.N + 1):
		for i in range(1, 19):
			var id: String = m.who(f, i); if id == "rent": continue
			var key := key_of(id, f, i); var t: Dictionary = m.tile(i); var p: Dictionary = places.get_or_add(key, {"areas": [], "openings": [], "low": (f - 1) * m.UP - 1.5, "high": (f if id != "arcade" else 2) * m.UP - 0.4})
			p.areas.append(PackedVector2Array([_v(t.front_a), _v(t.front_b), _v(t.back_b), _v(t.back_a)])); p.openings.append([_v(t.front_a), _v(t.front_b)])
			if id == "arcade": p.low = -1.5
	for id: String in m.C.extensions:
		if not places.has(id + " 1"): continue
		places[id + " 1"].areas.append(m._flat(m.C.extensions[id]))      # from outside one sees only its timber (look_hall.gd)
	var e: Dictionary = m.tile(1); var out := (_v(e.back_a) + _v(e.back_b)) * 0.5 - _v(e.at); out = out.normalized() * 23.0; var side := out.orthogonal().normalized() * 6.0; places["entry 1"].areas.append(PackedVector2Array([_v(e.back_a) - side * 1.5, _v(e.back_b) + side * 1.5, _v(e.back_b) + side * 1.5 + out, _v(e.back_a) - side * 1.5 + out]) if (_v(e.back_b) - _v(e.back_a)).dot(side) > 0.0 else PackedVector2Array([_v(e.back_a) + side * 1.5, _v(e.back_b) - side * 1.5, _v(e.back_b) - side * 1.5 + out, _v(e.back_a) + side * 1.5 + out]))      # the path into the forest

## Shops of several tiles are one place; the arcade is one on both its floors. Lounges are one each.
func key_of(id: String, f: int, i := 0) -> String: return "arcade 1" if id == "arcade" else "%s %d %d" % [id, f, i] if id == "lounge" else "%s %d" % [id, f]

## Which place the eye is in: a key of `places`, or "hall".
func at(eye: Vector3) -> String:
	if eye == _eye: return _in
	_eye = eye; _in = "hall"; var p := Vector2(eye.x, eye.z)
	for k: String in places: var q: Dictionary = places[k]; if eye.y > q.low and eye.y < q.high and q.areas.any(func(a: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, a)): _in = k; break
	return _in

## May something of this place be seen from here? `beyond`: and through these openings of its own, one after the other, such as its window.
func sees(key: String, eye: Vector3, beyond := []) -> bool:
	var here := at(eye); if here == key: return true
	if not places.has(key): return true
	for target: Array in places[key].openings:
		if here == "hall": if beyond.is_empty() or _through(eye, [target] + beyond): return true
		else: continue
		for own: Array in (places[here].openings if here != "hall" else []): if _through(eye, [own, target] + beyond): return true
	return false

## Is there a straight line from the eye through all of these?
func _through(eye: Vector3, openings: Array) -> bool:
	var e := Vector2(eye.x, eye.z); var from := -INF; var to := INF; var mid := 0.0; var first := true
	for o: Array in openings:
		var a: Vector2 = o[0]; var b: Vector2 = o[1]; var d := (b - a).normalized() * WIDER; a -= d; b += d
		if Geometry2D.get_closest_point_to_segment(e, a, b).distance_to(e) < 0.6: continue      # right in it
		var x := (a - e).angle(); var y := (b - e).angle(); var w := wrapf(y - x, -PI, PI); var c := x + w * 0.5
		if first: mid = c; first = false
		c = wrapf(c - mid, -PI, PI); from = maxf(from, c - absf(w) * 0.5); to = minf(to, c + absf(w) * 0.5)
		if from > to: return false
	return true

## The one way to hide a part of the building, or to show it.
func show(n: Node3D, on: bool) -> void:
	parts[n] = on; if not counted and n.visible != on: n.visible = on
