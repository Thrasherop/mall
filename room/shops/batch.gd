extends RefCounted
## Gathers models that never move: everything of one material becomes one mesh.

const HALL := "res://parts/hall/materials/"
var _tools := {}
static var _open := {}

static func tex(dir: String, n: String) -> Texture2D:      # pictures the hall has too lie only there
	var own := dir + n + ".png"; return load(own if ResourceLoader.exists(own) else HALL + n + ".png")

## The meshes of a model: [name, mesh, where it stands in it].
static func pieces(path: String) -> Array:
	if _open.has(path): return _open[path]
	var root: Node = (load(path) as PackedScene).instantiate(); var out := []; var list := root.find_children("*", "MeshInstance3D", true, false); if root is MeshInstance3D: list.append(root)
	for n: MeshInstance3D in list:
		var t := n.transform; var up := n.get_parent()
		while up is Node3D and up != root: t = (up as Node3D).transform * t; up = up.get_parent()
		out.append([str(n.name), n.mesh, t])
	root.free(); _open[path] = out; return out
static func forget() -> void: _open.clear()

func add(mesh: Mesh, i: int, at: Transform3D, paint: Material) -> void:
	if not _tools.has(paint): var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); _tools[paint] = st
	(_tools[paint] as SurfaceTool).append_from(mesh, i, at)

## A whole model; `paint` gives the material for a surface's name. `without`: pieces to leave out.
func put(path: String, at: Transform3D, paint: Callable, without := []) -> void:
	for p: Array in pieces(path):
		if p[0] in without: continue
		for i in (p[1] as Mesh).get_surface_count(): add(p[1], i, at * (p[2] as Transform3D), paint.call(str((p[1] as Mesh).surface_get_material(i).resource_name)))

func slab(at: Transform3D, size: Vector3, paint: Material) -> void: var b := BoxMesh.new(); b.size = size; add(b, 0, at, paint)

func finish(on: Node3D) -> void:
	for paint: Material in _tools:
		var n := MeshInstance3D.new(); n.mesh = (_tools[paint] as SurfaceTool).commit(); n.material_override = paint; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; on.add_child(n)
	_tools.clear()

static func faces(path: String, at: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array(); for p: Array in pieces(path): out.append_array((at * (p[2] as Transform3D)) * (p[1] as Mesh).get_faces())
	return out
static func at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
static func read(path: String) -> Variant: return JSON.parse_string(FileAccess.get_file_as_string(path))
