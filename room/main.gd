extends "res://kit/host.gd"
## The mall: its hall, and the rooms behind its shops. Rooms from other sites arrive as packs while you walk.

const Hall := preload("res://mall/hall.gd")
const Floor := preload("res://mall/floor.gd")
var hall: Node3D
var floor_: Node                     # what visitors put down for each other
var best := {}                       # the high scores, for rooms that show them
var _scores_cb: JavaScriptObject
var sent_to := ""                    # the shop named in the address, until its room is there

func start() -> void:
	note = ""
	hall = Hall.new(); add_zone(hall, Transform3D.IDENTITY, data, Callable(), true)
	floor_ = Floor.new(); add_child(floor_); floor_.setup(self); if js: _scores_cb = JavaScriptBridge.create_callback(_on_scores); js.onScores = _scores_cb
	home_spot = Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 4.3)); walker.place(home_spot.origin, 0.0)
	if js and hall.fronts.has(str(js.inside)) and hall.fronts[str(js.inside)].kind == "room": sent_to = str(js.inside); note = "Opening %s…" % hall.fronts[sent_to].shop.name
	if js and str(js.spot) != "": outside(str(js.spot))

func go_inside(id: String) -> void:
	var f: Node3D = hall.fronts[id]; if f.kind == "room" and f.shut == null: walker.place(f.room_at() * Vector3(0, 0.05, -1.2), f.global_rotation.y)

## You just came out of this shop: stand at its door, looking out and along the hall.
func outside(id: String) -> void:
	if not hall.fronts.has(id): return
	var f: Node3D = hall.fronts[id]; walker.place(f.to_global(Vector3(0, 0.05, 1.7)), f.global_rotation.y + PI + (0.6 if f.global_position.x > 0 else -0.6))

func leave_to(id: String, f: Node3D) -> void:
	if busy: return
	busy = true; say(); fly(Transform3D(f.global_basis, f.to_global(Vector3(0, 1.62, -1.2))), 0.6, func() -> void: if js: js.go(id))

## A room from another site: only its own folder is taken from the pack, never anything of the mall's or the kit's.
func pack_arrived(id: String, path: String, text: String) -> void:
	var f: Node3D = hall.fronts.get(id); var d: Variant = JSON.parse_string(text)
	if f == null or f.shut == null or not d is Dictionary or not ProjectSettings.load_resource_pack(path, false): return
	var script: Variant = load(str(d.script)); if not script is GDScript: return
	var zone: Node3D = script.new(); add_zone(zone, f.room_at(), d.data, func() -> void:
		f.open_up(zone); for o: Node3D in hall.others.get(id, []): o.open_up(zone)
		floor_.show_all(); if zone.has_method("scores") and not best.is_empty(): zone.scores(best)
		if id == sent_to: _arrive())

## Both from the shared service. A room that has tables shows them itself; an empty list means the service is gone.
func _on_scores(a: Array) -> void:
	var d: Variant = JSON.parse_string(str(a[0])); best = d if d is Dictionary else {}
	for z: Node3D in zones: if z.has_method("scores"): z.scores(best)
	say()

func pack_loading(id: String, part: float) -> void:
	var f: Node3D = hall.fronts.get(id)
	if f: f.waiting(part)
	for o: Node3D in hall.others.get(id, []): o.waiting(part)
	if part < 0.0 and id == sent_to: sent_to = ""; note = ""; say()

## The room someone was sent to has come. Whoever has already walked off by themselves is left alone.
func _arrive() -> void:
	var id := sent_to; sent_to = ""; note = ""; var p := walker.global_position - home_spot.origin
	if Vector2(p.x, p.z).length() < 0.4 and not busy: go_inside(id)
	say()

func _on_test(a: Array) -> void:
	if a.size() == 2 and str(a[0]) == "outside": outside(str(a[1])); a = []
	super(a)
