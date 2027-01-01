extends Node3D
## The management desk in the locker shop, and the board with the keypad in its middle. Their frame is the shop's tile. The desk's list is a
## page of its own (site/shared/locker-room.js), which asks for the password; nothing of it ever comes into the room.

var host: Node3D
var lockers: Node3D
var _board: Dictionary
var _desk: Dictionary                # offers nothing while there is no storage

func setup(h: Node3D, l: Node3D) -> void:
	host = h; lockers = l
	for a: Array in [["management", Vector3(4.4, 1.15, -9.2), "Management", "For whoever runs the mall."], ["board", Vector3(0, 1.15, -9.25), "Lockers", ""]]:
		var n := Node3D.new(); add_child(n); n.position = a[1]; var t := {"id": a[0], "node": n, "at": Vector3.ZERO, "reach": 2.3, "aim": 0.82, "front": true, "title": a[2], "text": a[3], "verb": ""}
		if a[0] == "management": _desk = t; t.act = func() -> void: if host.js: host.js.locker('{"do":"desk"}')
		else: _board = t
		host.add_target(t)

func _process(_dt: float) -> void:
	_desk.verb = "sign in" if lockers.on else ""; _desk.text = "For whoever runs the mall." if lockers.on else lockers.why
	_board.text = lockers.why if not lockers.on else "%d of %d are free. Walk up to one, and press %s." % [lockers.count - lockers.taken.size(), lockers.count, host.key("use")]
