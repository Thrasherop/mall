extends Node3D
## A shop's door, before and after its room has come. It stands at the middle of its front and looks into the hall (+Z). What one sees of the
## front itself is the hall's; here is only what closes it for now, and the words about the shop.

const Build := preload("res://kit/build.gd")
var host: Node3D
var shop := {}
var kind := "room"
var room_at := Transform3D.IDENTITY   # where the room behind it begins
var shut: Node3D
var portal: Node3D
var curtain: Node3D
var glass: ShaderMaterial
var words: Label3D
var part := 0.0
var target := {}
var gone := Callable()                # called when the room is there
var plain: Font = preload("res://kit/fonts/Righteous-Regular.ttf")

func setup(h: Node3D, d: Dictionary, door: Vector2, wide: float, n: int) -> void:
	host = h; shop = d; kind = "soon" if d.get("soon", false) else "room"
	shut = Node3D.new(); add_child(shut); Build.solid(shut, Vector3(0, door.y * 0.5, -0.45), Vector3(door.x, door.y, 0.5))
	curtain = Node3D.new(); add_child(curtain); var c := Color.html(d.colors[0]).lerp(Color("3a342e"), 0.35)
	for x: float in [-1.0, 1.0]: var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2((wide - door.x) * 0.5, door.y + 0.1); m.mesh = q; m.position = Vector3(x * (wide + door.x) * 0.25, door.y * 0.5, -0.5); m.material_override = Build.mat("glow_veil", {"glow_veil": c.to_html(false)}); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; curtain.add_child(m)
	portal = Node3D.new(); portal.position = Vector3(0, 0, -0.5); add_child(portal); var p := MeshInstance3D.new(); var s := QuadMesh.new(); s.size = door + Vector2(0.02, 0.1); p.mesh = s; p.position.y = door.y * 0.5; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass = ShaderMaterial.new(); glass.shader = preload("res://shops/portal.gdshader"); glass.set_shader_parameter("size", s.size); glass.set_shader_parameter("one", Color.html(d.colors[1])); glass.set_shader_parameter("two", Color.html(d.colors[1]).lerp(Color.WHITE, 0.35)); p.material_override = glass; portal.add_child(p)
	target = {"id": "shop:" + str(d.id) + (":%d" % n if n > 0 else ""), "node": self, "at": Vector3(0, 1.75, 0), "reach": 5.5, "title": str(d.name), "text": "", "verb": "", "act": again}; host.add_target(target); waiting(0.0)

## The room behind is still on its way (0 to 1), or it couldn't be fetched (-1).
func waiting(p: float) -> void:
	if portal == null: return
	part = p; var bad := p < 0.0; glass.set_shader_parameter("part", maxf(p, 0.0)); glass.set_shader_parameter("still", 1.0 if bad else 0.0); if words: words.free()
	words = Build.label("OPENING\nSOON" if kind == "soon" else "COULDN'T\nOPEN" if bad else "LOADING\n%d%%" % int(p * 100.0), plain, 1.5, 0.52, Color.html("fffaf1"), 1.15); words.position = Vector3(0, 1.6, 0.03); portal.add_child(words)
	target.text = str(shop.tagline) + ("\nOpening soon." if kind == "soon" else "\nIt couldn't be loaded." if bad else "\nThe room is still loading. The door opens by itself."); target.verb = "try again" if bad else ""

func open_up() -> void:
	if shut: shut.queue_free(); shut = null
	target.text = str(shop.tagline); target.verb = ""; if gone.is_valid(): gone.call()
	curtain.queue_free()
	if portal: words.free(); var p := portal; portal = null; var t := create_tween(); t.tween_method(func(k: float) -> void: glass.set_shader_parameter("gone", k), 0.0, 1.0, 0.7); t.tween_callback(p.queue_free)

func again() -> void: if part < 0.0: waiting(0.0); if host.js: host.js.again(str(shop.id))
