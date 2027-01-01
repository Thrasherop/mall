extends RefCounted
## The arcade's rooms on both floors (parts/arcade), without its machines. `root` stands in the shop's own frame.

const Batch := preload("res://shops/batch.gd")
const Build := preload("res://kit/build.gd")
const Shapes := preload("res://shapes.gd")
const DIR := "res://parts/arcade/"
const KINDS := ["art", "pile", "pulse", "panels", "vinyl", "tube"]      # the order its shader knows them in
var paints := {}
var map: Dictionary

func _paint(key: String, f: int) -> Material:
	var id := key + str(f) if key == "pile" else key
	if paints.has(id): return paints[id]
	var p := ShaderMaterial.new(); paints[id] = p
	if key == "glass": p.shader = load(DIR + "project/arcade_glass.gdshader"); return p
	p.shader = load(DIR + "project/surface.gdshader"); p.set_shader_parameter("finish", KINDS.find(key)); p.set_shader_parameter("paint", Batch.tex(DIR + "materials/", key))
	if key == "pile": p.set_shader_parameter("spill", Batch.tex(DIR + "materials/", "pools%d" % f))
	return p

## What one sees from all over the hall: these files are there from the start, the others come with the room.
func signs(m: Node3D, on: Node3D) -> void:
	var b := Batch.new(); map = Batch.read(DIR + "stations.json")
	for f in [1, 2]: for a: Dictionary in map.fronts: b.put(DIR + "marquee.glb", Batch.at(a.at[0], (f - 1) * float(m.UP), a.at[1], deg_to_rad(a.turn)), func(k: String) -> Material: return _paint(k, f))
	b.finish(on)

## The rooms: one node for each floor.
func build(m: Node3D, floors: Array) -> void:
	map = Batch.read(DIR + "stations.json"); var up: float = m.UP; var fr: Transform3D = (floors[0] as Node3D).global_transform; var b := Batch.new()
	for f in [1, 2]:
		var y: float = (f - 1) * up; var paint := func(k: String) -> Material: return _paint(k, f)
		b.put(DIR + "shell_%d.glb" % f, Transform3D.IDENTITY, paint); b.put(DIR + "fittings_%d.glb" % f, Batch.at(0, y, 0), paint); Shapes.body(m.solid, Batch.faces(DIR + "fittings_%d.glb" % f, fr * Batch.at(0, y, 0))).name = "Arcade fittings %d" % f
		if f == 1: b.put(DIR + "orbit.glb", Batch.at(map.places[0].at[0], 0, map.places[0].at[1]), paint)
		for p: Dictionary in map.props:
			if int(p.floor) != f: continue
			var t := Batch.at(p.at[0], y, p.at[1], deg_to_rad(p.turn)); b.put(DIR + str(p.model) + ".glb", t, paint); var high: float = {"stool": 0.73, "change": 1.96}.get(p.model, 2.9); m.stop(fr * t * Batch.at(0, high * 0.5, 0), Vector3(p.size[0], high, p.size[1]))
		b.finish(floors[f - 1])
