extends Node3D
## The room behind the Orrery shop: a small planetarium with one big screen to play on.

const Build := preload("res://kit/build.gd")
const M := "res://mall/models/"
const TINT := {"main": "0f1f44", "accent": "ffb13d", "plum": "121c3d", "dark": "0a1026", "glow_a": "ffd27a", "glow_b": "a9ccff"}
const SCREEN := Vector2(2.4, 1.5)

func inside(p: Vector3) -> bool: return absf(p.x) < 3.9 and p.z < 0.1 and p.z > -8.2 and p.y > -1.0 and p.y < 5.0
func mood() -> Dictionary: return {"sky": Color(0.02, 0.03, 0.09), "ambient": Color(0.72, 0.8, 1.0), "energy": 1.0, "fog": Color(0.03, 0.05, 0.14), "fog_density": 0.012}
func watch(p: Vector3, _here: bool) -> void: visible = p.z < 9.0 and absf(p.x) < 12.0

func build(host: Node3D, d: Dictionary) -> void:
	name = "Observatory"; add_child(Build.piece(M + "observatory.glb", TINT, Vector3(7.6, 0.05, 0.05)))
	Build.solid(self, Vector3(0, -0.25, -4), Vector3(8.4, 0.5, 8.4)); Build.solid(self, Vector3(0, 5.2, -4), Vector3(8.4, 0.4, 8.4)); Build.solid(self, Vector3(0, 2.5, -8.2), Vector3(8.4, 5.4, 0.5))
	for s: float in [-1.0, 1.0]: Build.solid(self, Vector3(s * 4.0, 2.5, -4), Vector3(0.5, 5.4, 8.4)); Build.solid(self, Vector3(s * 2.6, 2.5, -0.05), Vector3(2.9, 5.4, 0.25)); Build.solid(self, Vector3(s * 3.5, 0.22, -4), Vector3(0.6, 0.45, 5.5))
	Build.solid(self, Vector3(0, 3.9, -0.05), Vector3(2.4, 2.1, 0.25))
	var c := Build.piece(M + "space_console.glb", TINT, Vector3(3.4, 0.8, 0.7)); c.position = Vector3(0, 0, -7.92); add_child(c); Build.solid(self, Vector3(0, 0.45, -7.5), Vector3(3.4, 0.9, 0.9))
	var old := c.find_child("screen", true, false) as Node3D; if old: old.visible = false
	var screen := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = SCREEN; screen.mesh = q; screen.position = Vector3(0, 1.75, 0.125); c.add_child(screen)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color.html("0a1026"); screen.material_override = mat
	var id := str(d.id); if host.js: Build.picture(self, host.js.absolute(str(d.cover)), func(t: Texture2D) -> void: mat.albedo_texture = t; mat.albedo_color = Color.WHITE)
	host.add_target({"id": id, "node": c, "at": Vector3(0, 1.6, 0.2), "reach": 4.2, "title": str(d.title), "text": str(d.text), "verb": "play", "act": func() -> void: host.play({"id": id}, screen, SCREEN), "info": func() -> void: if host.js: host.js.info(id), "warm": func() -> void: if host.js: host.js.warm(id)})
	for z: float in [-2.5, -6.0]: var o := OmniLight3D.new(); o.position = Vector3(0, 3.2, z); o.omni_range = 6.0; o.light_energy = 0.9; o.light_color = Color.html("ffd9a0") if z > -4.0 else Color.html("8fb4ff"); add_child(o)
