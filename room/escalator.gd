extends Node3D
## One lane of an escalator along any path: straight, curved, or both. It carries whoever stands on it, and can be walked on both ways.
##
##   var e := Escalator.new(); parent.add_child(e); e.position = …; e.setup(host, {…})
##
## Its origin is on the lower floor, in the middle of the line where the steps begin; it sets off towards -Z. Turn it as you like.
##   path         what the middle of the lane does, from the bottom up: {"line": metres} or {"arc": radius, "turn": degrees}, + is to the left
##   rise, flat   how high it goes, and how much is level at each end
##   step_half, half, rail_at, rail_high, under    half the width of a step and of the whole; where the handrail runs and how high; how thick it is below the steps
##   newel        how far the handrails reach beyond the steps, over the floor
##   speed        along the slope. up: which way it runs
##   turns_view   whether a curve also turns the visitor's view, as it would turn their feet (true)
##
## What one sees (_look) and what one stands on (_stand) are apart, and both ask where(s), so other models can take the place of the first.
## The walker asks carry(); see "carry" in kit/walker.gd.

const Shapes := preload("res://shapes.gd")
const PITCH := 0.4                    # from one step to the next
const BLEND := 0.72                   # the slope begins and ends over this length, as on a real one: no kink underfoot
const LIP := 0.01                     # the steps lie this much above the floors they meet, so it is clear what one stands on
const SOFT := 0.5                     # the first and last half metre carry more slowly, so nobody is jerked

var host: Node3D
var o := {}
var length := 0.0
var slope := 0.0                      # metres up per metre along the floor
var pace := 0.0                       # metres along the floor per second
var _parts: Array[Dictionary] = []    # the path: {from, long, at: Vector2 (x, z), way: heading, r, t}
var _middle := Vector3.ZERO

func setup(h: Node3D, options: Dictionary) -> void:
	host = h; o = {"flat": 0.72, "step_half": 0.5, "half": 0.75, "rail_at": 0.6, "rail_high": 1.07, "under": 0.61, "newel": 0.49, "speed": 1.0, "up": true, "turns_view": true, "tint": Color("cfd5d2"), "rail_tint": Color("3a4442")}; o.merge(options, true)
	var at := Vector2.ZERO; var way := 0.0
	for p: Dictionary in o.path:
		var part := {"from": length, "at": at, "way": way, "r": float(p.get("arc", 0.0)), "t": signf(float(p.get("turn", 0.0))), "long": float(p.line) if p.has("line") else deg_to_rad(absf(float(p.turn))) * float(p.arc)}
		_parts.append(part); length += part.long; var e := _on(part, part.long); at = e[0]; way = e[1]
	slope = float(o.rise) / (length - 2.0 * float(o.flat)); pace = float(o.speed) * cos(atan(slope)); _stand(); _look()

# ---------------------------------------------------------------- the path

static func _ahead(way: float) -> Vector2: return Vector2(-sin(way), -cos(way))
static func _left(way: float) -> Vector2: return Vector2(-cos(way), sin(way))
func _on(p: Dictionary, s: float) -> Array:
	if p.r == 0.0: return [p.at + _ahead(p.way) * s, p.way]
	var way: float = p.way + p.t * s / p.r; return [p.at + _left(p.way) * p.t * p.r - _left(way) * p.t * p.r, way]

## The middle of the lane after s metres: [Vector2(x, z), heading, how sharply it turns (1 / radius, + to the left)]. Before 0 and past the end it goes straight on.
func along(s: float) -> Array:
	if s <= 0.0: var a := _on(_parts[0], 0.0); return [a[0] + _ahead(a[1]) * s, a[1], 0.0]
	if s >= length: var b := _on(_parts[-1], _parts[-1].long); return [b[0] + _ahead(b[1]) * (s - length), b[1], 0.0]
	for p in _parts: if s <= p.from + p.long: var c := _on(p, s - p.from); return [c[0], c[1], 0.0 if p.r == 0.0 else p.t / p.r]
	return [Vector2.ZERO, 0.0, 0.0]

func high(s: float) -> float:
	var a: float = o.flat - BLEND * 0.5; var u := clampf(s - a, 0.0, length - 2.0 * a); var run := length - 2.0 * a
	return slope * (_ease(u) - _ease_in(u - (run - BLEND)))
static func _ease(u: float) -> float: return u * u / (2.0 * BLEND) if u < BLEND else u - BLEND * 0.5
static func _ease_in(u: float) -> float: return u * u / (2.0 * BLEND) if u > 0.0 else 0.0
func steep(s: float) -> float: return (high(s + 0.02) - high(s - 0.02)) / 0.04

## A point of it: s along, w to the right for someone going up, h above the steps.
func where(s: float, w := 0.0, h := 0.0) -> Vector3: var a := along(s); var p: Vector2 = a[0] - _left(a[1]) * w; return Vector3(p.x, high(s) + h, p.y)

## And back: [s, w] of the nearest place on the lane.
func find(p: Vector3) -> Vector2:
	var q := Vector2(p.x, p.z); var best := Vector2.ZERO; var near := INF
	for i in _parts.size():
		var part := _parts[i]; var s := 0.0; var first := i == 0; var last := i == _parts.size() - 1
		if part.r == 0.0: s = (q - part.at).dot(_ahead(part.way))
		else:
			var c: Vector2 = part.at + _left(part.way) * part.t * part.r; var v := q - c; var from: Vector2 = -_left(part.way) * float(part.t); s = wrapf(-from.angle_to(v) * part.t, -PI * 0.75, PI * 1.25) * part.r
			if first and s < 0.0: s = (q - part.at).dot(_ahead(part.way))
			elif last and s > part.long: var e := _on(part, part.long); s = part.long + (q - e[0]).dot(_ahead(e[1]))
		if not first: s = maxf(s, 0.0)
		if not last: s = minf(s, part.long)
		var a := along(part.from + s); var d := q.distance_to(a[0]); if d < near - 0.0001: near = d; best = Vector2(part.from + s, -(q - (a[0] as Vector2)).dot(_left(a[1])))
	return best

# ---------------------------------------------------------------- carrying

## Where it takes someone whose feet are at p in dt seconds, and how fast it turns them. They stay as far from the middle and as high above the steps as they were.
func carry(p: Vector3, dt: float) -> Array:
	var l := to_local(p); var f := find(l); var way := 1.0 if o.up else -1.0; var s: float = f.x; var newel: float = o.newel
	var out := length - s if o.up else s; var into := length - out       # metres left to go, and gone
	if into < 0.0 or out < -newel: return [p, 0.0]                        # on the plate before the first step nothing pulls yet
	var k := lerpf(0.4, 1.0, smoothstep(0.0, SOFT, into)); if out < SOFT: k = minf(k, lerpf(0.4, 1.0, smoothstep(-newel, SOFT, out)))      # past the last step just far enough to stand clear of the handrails
	var u := pace * k * way; var to := s + u * dt; return [to_global(where(to, f.y, l.y - high(s))), (along(s + u * dt * 0.5)[2] as float) * u if o.turns_view else 0.0]

## How high the feet of someone on it are at p. A round foot (the walker is a capsule) stands a little higher on a slope than a point would.
func height(p: Vector3) -> float:
	var s := find(to_local(p)).x; var k := steep(s); return global_position.y + high(s) + LIP * clampf(minf(s, length - s) / float(o.newel) + 1.0, 0.0, 1.0) + 0.3 * (sqrt(1.0 + k * k) - 1.0) - 0.001

## Walking onto it: a gentle pull to the middle, so nobody hangs on the end of a handrail.
func _physics_process(dt: float) -> void:
	if host == null or not host.can_move(): return
	var w: CharacterBody3D = host.walker
	if w.global_position.distance_squared_to(_middle) > 144.0: return
	var l := to_local(w.global_position); var top: bool = l.y > float(o.rise) * 0.5; var n := float(o.newel)
	if l.y < -0.5 or l.y > float(o.rise) + 0.9 or absf(l.y - (float(o.rise) if top else 0.0)) > 0.9: return
	var a := along(length if top else 0.0); var q: Vector2 = Vector2(l.x, l.z) - (a[0] as Vector2); var ahead := _ahead(a[1]) * (-1.0 if top else 1.0); var far := -q.dot(ahead); var side := q.dot(_left(a[1])); var v := global_basis.inverse() * w.velocity; var towards := Vector2(v.x, v.z).dot(ahead)
	if far < -0.3 or far > n + 0.9 or absf(side) > float(o.half) + 0.12 or towards < 0.5 or absf(side) < 0.02: return
	var d := -_left(a[1]) * signf(side) * minf(absf(side), dt * 1.6); w.global_position += global_basis * Vector3(d.x, 0, d.y)

# ---------------------------------------------------------------- what one stands on and bumps into

func _stand() -> void:
	var n := ceili(length / 0.12); var top := PackedVector3Array(); var shell := PackedVector3Array(); var e: float = o.newel; var line: Array[float] = [-e]
	for i in n + 1: line.append(length * i / n)
	line.append(length + e); var inner: float = o.step_half + 0.02; var outer: float = o.half; var hold: float = o.rail_high; var under: float = o.under
	for i in line.size() - 1:
		var a := line[i]; var b := line[i + 1]; var up0 := 0.0 if i == 0 else LIP; var up1 := 0.0 if i == line.size() - 2 else LIP      # a slope of a centimetre over the plate, not a step
		Shapes.tri4(top, where(a, -outer, up0), where(a, outer, up0), where(b, outer, up1), where(b, -outer, up1))
		for s: float in [-1.0, 1.0]:
			Shapes.tri4(shell, where(a, s * inner, -0.1), where(b, s * inner, -0.1), where(b, s * inner, hold), where(a, s * inner, hold))
			Shapes.tri4(shell, where(a, s * inner, hold), where(b, s * inner, hold), where(b, s * outer, hold), where(a, s * outer, hold))
			Shapes.tri4(shell, where(a, s * outer, hold), where(b, s * outer, hold), where(b, s * outer, -under), where(a, s * outer, -under))
		Shapes.tri4(shell, where(a, -outer, -under), where(b, -outer, -under), where(b, outer, -under), where(a, outer, -under))
	for s: float in [-1.0, 1.0]: for x: float in [line[0], line[-1]]: Shapes.tri4(shell, where(x, s * inner, -0.1), where(x, s * outer, -0.1), where(x, s * outer, hold), where(x, s * inner, hold))
	var floor_ := Shapes.body(self, top); floor_.name = "Steps"; floor_.set_meta("carry", carry); floor_.set_meta("height", height); Shapes.body(self, shell).name = "Sides"

# ---------------------------------------------------------------- what one sees: parts/transport

func _look() -> void: _middle = to_global(where(length * 0.5)); preload("res://parts/transport/ride.gd").install(self); _shade()

## Its shadow comes from a plain shape: the model has a hundred times as many corners.
func _shade() -> void:
	for n: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := Shapes.new(); var n := ceili(length / 0.5); var w: float = o.half; var under := -float(o.under); var rail: float = o.rail_high; var at: float = o.rail_at
	for i in n:
		var a := length * i / n; var b := length * (i + 1) / n; s.quad(where(a, -w, under), where(a, w, under), where(b, w, under), where(b, -w, under), Color.WHITE)
		for x: float in [-1.0, 1.0]: s.quad(where(a, x * w, under), where(b, x * w, under), where(b, x * w, 0.18), where(a, x * w, 0.18), Color.WHITE); s.quad(where(a, x * at, rail - 0.04), where(b, x * at, rail - 0.04), where(b, x * at, rail + 0.04), where(a, x * at, rail + 0.04), Color.WHITE)
	var m := MeshInstance3D.new(); m.mesh = s.mesh(false); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; m.name = "Shade"; add_child(m)
