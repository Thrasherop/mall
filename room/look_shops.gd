extends Node3D
## The doors and signs of the shops whose rooms come later, as packs: the arcade, the library, the gallery, the Stables and Block by Block.

const Door := preload("res://shops/door.gd")
const ArcadeShell := preload("res://shops/arcade_shell.gd")
const GalleryShell := preload("res://shops/gallery_shell.gd")
const BlocksShell := preload("res://shops/blocks_shell.gd")
const STABLES := "res://parts/stables/"
var m: Node3D
var clocks: Array = []                # what has an `hour`
var seen: Array = []                  # [node, frame]: signs are drawn for whoever is on the hall's side of them
var _last := Vector3(INF, 0, 0)

func build(mall: Node3D) -> void:
	m = mall; name = "Shops"; m.add_child(self); _signs()
	for s: Dictionary in m.shop_list:
		if not m.P.has(s.id): continue
		var place: Dictionary = m.P[s.id]; var at := room_of(str(s.id)); var n := 0
		for f in range(1, m.N + 1):
			for i in range(1, 19):
				if m.who(f, i) != s.id: continue
				var d := Door.new(); add_child(d); d.transform = m.frame(m.tile(i), f); d.setup(m.host, s, Vector2(m.M.tile.door[0], m.M.tile.door[1]), m.C.tile_width, n); d.room_at = at; n += 1
				if m.fronts.has(s.id): m.others.get_or_add(s.id, []).append(d)
				else: m.fronts[s.id] = d
				if s.id == "library": d.gone = func() -> void: for t: Node in m.find_children("Hall title library*", "", false, false): t.visible = false      # its own sign comes with the room

## Where each room's own frame lies: as its script counts.
func room_of(id: String) -> Transform3D:
	match id:
		"arcade": return m.frame(m.C.two_tile_shops.arcade)
		"horses": return m.frame(m.C.two_tile_shops.horses).translated_local(Vector3(0, 0, -float(m.M.tile.front_depth)))
		"library": return m.frame(m.tile(int(m.P.library.tiles[0]))).translated_local(Vector3(0, 0, -float(m.C.library_from)))
	return m.frame(m.tile(int(m.P[id].tiles[0])))

func _node(n: String, at: Transform3D) -> Node3D: var o := Node3D.new(); o.name = n; add_child(o); o.transform = at; seen.append([o, at]); return o

func _signs() -> void:
	ArcadeShell.new().signs(m, _node("Arcade signs", room_of("arcade"))); var a := GalleryShell.new(); a.gallery_sign(_node("Gallery sign", room_of("gallery"))); clocks.append(a.finishes)
	var two: Transform3D = m.frame(m.C.two_tile_shops.horses); var b := GalleryShell.new(); var n := _node("Stables front", two); b.stables_signs(n); clocks.append(b.finishes)
	var kit: RefCounted = load(STABLES + "display.gd").new(); kit.bind(n); for q: Array in JSON.parse_string(FileAccess.get_file_as_string("res://parts/gallery/bays.json")): var f: Node3D = kit.piece("front_stable"); n.add_child(f); f.transform = Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2]))      # with its lit cases, in the place of the hall's glass
	clocks.append(kit); BlocksShell.new().signs([_node("Blocks sign", m.frame(m.tile(17))), _node("Landscape sign", m.frame(m.tile(18)))])

func set_hour(h: float) -> void: for c: Object in clocks: c.hour = h

func refresh(eye: Vector3) -> void:
	if eye.distance_squared_to(_last) < 0.16: return
	_last = eye; for s: Array in seen: var on: bool = ((s[1] as Transform3D).affine_inverse() * eye).z > -0.6; if s[0].visible != on: s[0].visible = on
func _process(_dt: float) -> void: refresh(m.host.walker.cam.global_position)
