extends Node3D
## The umbrella stand by the glass doors. Its own frame is the stand's: on the floor, +z to the hall. Everyone finds four in it. One that is
## left somewhere or put in a locker is back in the stand after a while, as a machine's prizes are; any umbrella can be put in a free place.

const BACK_AFTER := 120.0            # seconds
const SLOTS := 4
var host: Node3D
var things: Node
var stand: Array = []                # per place: the umbrella in it, or null
var back := [0.0, 0.0, 0.0, 0.0]     # seconds until an empty place is filled again; 0: its umbrella is only in someone's hand
var _spot: Node3D
var _all: Dictionary

func setup(h: Node3D, t: Node) -> void:
	host = h; things = t; for k in SLOTS: stand.append(null); _fill(k)
	_spot = Node3D.new(); add_child(_spot); _spot.position = Vector3(0, 0.95, 0); _spot.visible = false
	_all = {"id": "stand", "node": _spot, "at": Vector3.ZERO, "reach": 2.4, "aim": 0.86, "title": "Umbrella stand", "text": "", "verb": "", "takes": ["umbrella"], "take_verb": "put it in", "take_act": _put_in}; host.add_target(_all)

func at(k: int) -> Transform3D: return Transform3D(Basis(Vector3.BACK, PI), Vector3((k - (SLOTS - 1) * 0.5) * 0.212, 0.937, 0))

func _fill(k: int) -> void:
	var n: Node3D = things.make("umbrella", k + 1); add_child(n); n.transform = at(k); stand[k] = n; back[k] = 0.0
	host.add_target({"id": "umbrella:%d" % k, "node": n, "at": Vector3.ZERO, "reach": 2.4, "aim": 0.9, "title": "Umbrella", "text": "", "verb": "take it", "empty_hand": true, "act": _take.bind(k, n)})

func _take(k: int, n: Node3D) -> void:
	var t := {"id": "umbrella", "node": n, "drop": {"kind": "umbrella", "variant": k + 1}, "slot": k, "spent": func(x: Node3D) -> void: _lose(k, x)}; t.merge(things.as_umbrella(n)); host.take(t)

## It stays where it was left, as something on the floor or in a locker. Another one comes into the stand later.
func _lose(k: int, n: Node3D) -> void: host.targets = host.targets.filter(func(t: Dictionary) -> bool: return not is_same(t.node, n)); n.queue_free(); stand[k] = null; back[k] = BACK_AFTER

func _free() -> int:
	for k in SLOTS: if stand[k] == null: return k
	return -1

func _put_in() -> void:
	if not host.held.get("stray", false): host.put_back(); return
	var k := _free(); if k < 0: host.tell("The stand is full."); return
	things.gone(host.held); _fill(k); host.sound("clunk", stand[k], -14.0)

func _process(dt: float) -> void:
	for k in SLOTS: if stand[k] == null: back[k] -= dt; if back[k] <= 0.0: _fill(k)
	_spot.visible = host.held.get("kind", "") == "umbrella" and not host.held.has("took")      # the one just taken: only after a step away, so that E can open it at once
