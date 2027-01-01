extends "res://kit/host.gd"
## The mall: its building, and the rooms behind its shops. A room comes as a pack once someone is near its door; until then a curtain hangs
## behind its windows and the doorway says how far it is. Rooms are entered by walking in.

const Mall := preload("res://mall.gd")
const Works := preload("res://works/works.gd")
const Pilot := preload("res://pilot.gd")
const NEAR := 27.0                   # how close to its door one must be before a room is fetched
const INSIDE := 2                    # the layer of what is in the rooms: the hall's sun never shines there, the kit's own two lights do
var hall: Node3D
var works: Node3D                    # lockers, doors, umbrellas, and the floor that keeps things: what one uses by hand
var pilot: Node
var watcher: Node                    # only in tests/seen.mjs
var best := {}                       # the high scores, for rooms that show them
var _more: Array = []
var sent_to := ""                    # the shop named in the address, until its room is there
var wanted := {}
var _day := {}                       # the hall's own light in the air at this hour
var clock := false
var _tock := 0.0
var _look := 0.0

func join(_root: Node3D, _then := Callable()) -> void: pass      # the building is in a few big pieces already, and in the rooms hardly anything is without a picture on it

## For the tests: when each stage of loading was reached, by the page's own clock.
func _mark(what: String) -> void: if js and js.mark != null: js.mark(what)

func start() -> void:
	note = ""; _mark("engine runs"); if js and js.soon != null and not bool(js.soon()): RenderingServer.render_loop_enabled = false; _blind = true      # see tools/early.js
	if js == null and data.is_empty(): data = {"layout": JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../layout.json"))), "shops": []}; if OS.get_environment("FLOORS") != "": data["floors"] = int(OS.get_environment("FLOORS"))
	for l: DirectionalLight3D in [sun, fill]: l.light_cull_mask = INSIDE
	hall = Mall.new(); add_zone(hall, Transform3D.IDENTITY, data, Callable(), true); get_tree().node_added.connect(_added); pilot = Pilot.new(); add_child(pilot); pilot.setup(self)
	_mark("mall built"); set_hour(str(data.get("hour", "utah"))); mood = MOOD.duplicate(); mood.merge(hall.mood(), true); for w: Node in get_children(): if w is WorldEnvironment: w.environment = hall.hall.cycle.env
	works = Works.new(); add_child(works); works.setup(self, hall.rooms_look, range(hall.N).map(func(k: int) -> float: return k * hall.UP)); if js: var cb := JavaScriptBridge.create_callback(_on_scores); _more.append(cb); js.onScores = cb
	go_to("start"); home_spot = Transform3D(Basis(Vector3.UP, walker.yaw), walker.global_position)
	if js and hall.fronts.has(str(js.inside)) and hall.fronts[str(js.inside)].kind == "room": sent_to = str(js.inside); note = "Opening %s…" % hall.fronts[sent_to].shop.name; outside(sent_to, true); home_spot = Transform3D(Basis(Vector3.UP, walker.yaw), walker.global_position)
	elif js and hall.fronts.has(str(js.spot)): outside(str(js.spot))
	elif js and hall.spots.has(str(js.spot)): go_to(str(js.spot))

# ---------------------------------------------------------------- where one goes

## While a thing is on its way between a hand, the floor and a locker, the keys for it wait.
func use() -> void: if not works.ties("use"): super()
func _act(what: String) -> void: if what == "use" or not works.ties(what): super(what)

func go_to(id: String) -> void: var p: Array = hall.spots[id]; walker.place(p[0], p[1])
func go_inside(id: String) -> void: var f: Node3D = hall.fronts[id]; if f.kind == "room" and f.shut == null: walker.place(f.to_global(Vector3(0, 0.05, -1.25)), f.global_rotation.y)
## At this shop's door: looking at it, or, for whoever just came out, along the hall.
func outside(id: String, at_it := false) -> void:
	if not hall.fronts.has(id): return
	var f: Node3D = hall.fronts[id]; walker.place(f.to_global(Vector3(0, 0.05, 2.0)), f.global_rotation.y + (0.0 if at_it else PI + (0.6 if f.global_position.x > 0 else -0.6)))

# ---------------------------------------------------------------- the rooms

var _blind := false
func _process(dt: float) -> void:
	if _blind and bool(js.soon()): _blind = false; RenderingServer.render_loop_enabled = true; _mark("programs ready")
	super(dt); _air(dt); _tock += dt; _look += dt
	if clock and _tock > 60.0: _tock = 0.0; _hour(_utah())
	if _look > 0.25: _look = 0.0; _ask_near()
	_quality()

## Asks the page for the rooms whose doors are near, the nearest first.
func _ask_near() -> void:
	if js == null or js.want == null: return
	var p := walker.global_position; var list := []
	for id: String in hall.fronts:
		if wanted.has(id) or hall.fronts[id].kind != "room": continue
		var d: float = hall.fronts[id].global_position.distance_to(p); for o: Node3D in hall.others.get(id, []): d = minf(d, o.global_position.distance_to(p))
		if d < NEAR or id == sent_to: list.append([0.0 if id == sent_to else d, id])
	list.sort(); for l: Array in list: wanted[l[1]] = true; js.want(l[1])

## A room from another site: only its own files are taken from the pack, never anything of the mall's or the kit's.
func pack_arrived(id: String, path: String, text: String) -> void:
	var f: Node3D = hall.fronts.get(id); var d: Variant = JSON.parse_string(text)
	if f == null or f.shut == null or not d is Dictionary or not ProjectSettings.load_resource_pack(path, false): return
	var script: Variant = load(str(d.script)); if not script is GDScript: return
	var t := Time.get_ticks_msec(); var zone: Node3D = script.new(); add_zone(zone, f.room_at, d.data, func() -> void:
		f.open_up(); for o: Node3D in hall.others.get(id, []): o.open_up()
		works.ground.show_all(); if zone.has_method("scores") and not best.is_empty(): zone.scores(best)
		if id == sent_to: _arrive())
	hall.took["room " + id] = Time.get_ticks_msec() - t; if "hour" in zone: zone.hour = hour
	for n: Node in zone.find_children("*", "", true, false): _indoors(n)

func _added(n: Node) -> void:
	if n is VisualInstance3D: for z in zones: if z != hall and z.is_ancestor_of(n): _indoors(n); return
func _indoors(n: Node) -> void:
	if n is Light3D: n.light_cull_mask = INSIDE
	elif n is GeometryInstance3D and n.layers == 1: n.layers = INSIDE; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func pack_loading(id: String, part: float) -> void:
	var f: Node3D = hall.fronts.get(id)
	if f: f.waiting(part)
	for o: Node3D in hall.others.get(id, []): o.waiting(part)
	if part < 0.0 and id == sent_to: sent_to = ""; note = ""; say()

## The room someone was sent to has come. Whoever has already walked off by themselves is left alone.
func _arrive() -> void:
	var id := sent_to; sent_to = ""; note = ""; var p := walker.global_position - home_spot.origin
	if Vector2(p.x, p.z).length() < 0.4 and not busy: go_inside(id)
	go_home_is_entry(); say()
func go_home_is_entry() -> void: var s: Array = hall.spots.start; home_spot = Transform3D(Basis(Vector3.UP, s[1]), s[0])

## Both from the shared service. A room that has tables shows them itself; an empty list means the service is gone.
func _on_scores(a: Array) -> void:
	var d: Variant = JSON.parse_string(str(a[0])); best = d if d is Dictionary else {}
	for z: Node3D in zones: if z.has_method("scores"): z.scores(best)
	say()

# ---------------------------------------------------------------- the time of day

var hour := 12.0
## As one value: an hour such as "17.5", or "utah" for the clock there.
func set_hour(t: String) -> void: clock = t == "utah"; _hour(_utah() if clock else clampf(float(t), 0.0, 24.0))
func _hour(h: float) -> void:
	hour = h; hall.set_hour(h); for z in zones: if z != hall and "hour" in z: z.hour = h
	var e: Environment = hall.hall.cycle.env; _day = {"ambient": e.ambient_light_color, "energy": e.ambient_light_energy}; _mixed = -1.0
func _utah() -> float: var t: PackedStringArray = str(js.utah()).split(",") if js and js.utah != null else PackedStringArray(["12", "0"]); return float(t[0]) + float(t[1]) / 60.0

## In a room the air has that room's light; in the hall the hour's.
var _share := 0.0
var _mixed := -1.0
func _air(dt: float) -> void:
	var goal := 1.0 if here and here != hall and here.has_method("mood") else 0.0; _share = move_toward(_share, goal, dt * 2.5)
	if _share == _mixed and (_share == 0.0 or mood.energy == env.ambient_light_energy): return
	_mixed = _share; var e: Environment = hall.hall.cycle.env; e.ambient_light_color = (_day.ambient as Color).lerp(mood.ambient, _share); e.ambient_light_energy = lerpf(_day.energy, mood.energy, _share)

## On a slow computer the picture gets coarser step by step (host.gd); from the second step on the sun's shadows get simpler too.
var _level := 0
func _quality() -> void:
	if _sharp == _level: return
	_level = _sharp; var s: DirectionalLight3D = hall.hall.cycle.sun; RenderingServer.directional_shadow_atlas_set_size(4096 if _level < 2 else 2048, true); s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if _level < 3 else DirectionalLight3D.SHADOW_ORTHOGONAL; s.directional_shadow_max_distance = 57.0 if _level < 3 else 45.0; hall.living.shadows(_level < 3)

# ---------------------------------------------------------------- from the page

func _on_chosen(a: Array) -> void:
	var id := str(a[0])
	if id.begins_with("hour:"): set_hour(id.substr(5))
	elif id.begins_with("spot:") and hall.spots.has(id.substr(5)): blink(func() -> void: go_to(id.substr(5)))
	else: super(a)

func _on_test(a: Array) -> void:
	if a.is_empty(): super(a); return
	if works.test(a): return
	match str(a[0]):
		"go": go_to(str(a[1]))
		"walk": pilot.begin(JSON.parse_string(str(a[1])))
		"pilot": js.told(JSON.stringify(pilot.report()))
		"speed": Engine.time_scale = float(a[1]); Engine.physics_ticks_per_second = int(60 * float(a[1])); Engine.max_physics_steps_per_frame = 64
		"want": for id: String in hall.fronts: if not wanted.has(id) and hall.fronts[id].kind == "room": wanted[id] = true; js.want(id)
		"rooms": js.told(JSON.stringify(zones.slice(1).map(func(z: Node3D) -> String: return str(z.name))))
		"targets": js.told(JSON.stringify(targets.map(func(t: Dictionary) -> Dictionary: return {"id": str(t.get("id", "")), "title": str(t.get("title", "")), "verb": str(t.get("verb", ""))})))
		"outside": outside(str(a[1])); super([])
		"try": if str(a[1]) == "prompt": targets.clear()
		"spots": js.told(JSON.stringify({"spots": hall.spots.keys(), "titles": hall.titles}))
		"seen":
			if watcher == null: watcher = (load("res://watcher.gd") as GDScript).new(); add_child(watcher); watcher.setup(self)
			if str(a[1]) == "find": js.told(str(watcher.find(JSON.parse_string(str(a[2])))))
			elif str(a[1]) == "way": js.told(JSON.stringify(watcher.way(float(a[2]), float(a[3]), float(a[4]))))
			elif str(a[1]) == "private": js.told(JSON.stringify(watcher.private(JSON.parse_string(str(a[2])))))
			elif str(a[1]) == "blind": js.told(str(watcher.blind(str(a[2]))))
			else: js.told(JSON.stringify(watcher.look(int(a[1]), int(a[2]))))
		"stats":
			var v := get_viewport().get_viewport_rid(); var out := {"took": hall.took, "scale": get_viewport().scaling_3d_scale, "textures": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, "buffers": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT)}
			for k: Array in [["seen", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadow", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]: out[k[0]] = [RenderingServer.viewport_get_render_info(v, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_render_info(v, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]
			js.told(JSON.stringify(out))
		"hour": set_hour(str(a[1]))
		"sharp": _settled = true; _sharp = 0; get_viewport().scaling_3d_scale = float(a[1])
		"rides": js.told(JSON.stringify(hall.rides.map(_ride)))
		_: super(a); if a.size() == 6: _sub.visible = false; _cross.visible = false      # a picture

## For the tests: where one gets on and off, and the way between.
func _ride(r: Node3D) -> Dictionary:
	var at := func(s: float) -> Array: var p: Vector3 = r.to_global(r.where(s)); return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]
	var way := []; for k in 25: way.append(at.call(r.length * k / 24.0))
	return {"name": r.name, "up": r.o.up, "low": at.call(-1.7), "top": at.call(r.length + 1.7), "low_off": at.call(-0.4), "top_off": at.call(r.length + 0.4), "way": way}
