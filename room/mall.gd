extends Node3D
## The hall. Shops come from mall.json, so adding one never means editing this.
## The web page around it (shell.html) does the leaving; the two talk through window.mall.

const HALF := 7.0          # half the hall's width
const BAY := 8.0           # one shop unit
const EYE := 1.62
const FACE_LEAN := 0.14    # how far the directory leans back

var data: Dictionary = {}
var fronts: Array[Front] = []
var solids: Array[Vector3] = []        # round things you can't walk through: x, z, radius
var boxes: Array[Rect2] = []           # and square ones, in x/z
var cam: Camera3D
var yaw := 0.0
var pitch := 0.02
var z_near := 6.0
var z_far := -40.0
var target: Front = null
var leaving := false
var glide: Tween
var js: JavaScriptObject
var _cbs: Array = []
var hint: Label
var sub: Label
var cross: Label
var fade: ColorRect
var moved := 0.0
var font: Font = preload("res://fonts/Righteous-Regular.ttf")

func _ready() -> void:
	js = JavaScriptBridge.get_interface("mall") if OS.has_feature("web") else null
	var text: String = str(js.text) if js else FileAccess.get_file_as_string("res://../dist/mall.json")
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary: data = parsed
	_sky(); _build(); _hud()
	cam = Camera3D.new(); cam.fov = 68; cam.near = 0.12; cam.far = 90; add_child(cam)
	cam.position = Vector3(0, EYE, 4.0)
	if js:
		for pair: Array in [["onReturn", _on_return], ["onGoto", _on_goto]]:
			var cb := JavaScriptBridge.create_callback(pair[1]); _cbs.append(cb); js[pair[0]] = cb
		if js.spot: _outside(str(js.spot))
	cam.rotation = Vector3(pitch, yaw, 0)
	if js: js.ready()

func _sky() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color.html("5f8fc4"); sm.sky_horizon_color = Color.html("ffc58a")
	sm.ground_horizon_color = Color.html("ffc58a"); sm.ground_bottom_color = Color.html("b98a72")
	var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_64
	var e := Environment.new(); e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.html("ffe6cf"); e.ambient_light_energy = 0.62
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 1.6
	e.glow_enabled = true; e.glow_intensity = 0.45; e.glow_bloom = 0.03; e.glow_hdr_threshold = 1.0
	var w := WorldEnvironment.new(); w.environment = e; add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.95, 0.6, 0); sun.light_color = Color.html("ffd9a8"); sun.light_energy = 0.75; sun.light_specular = 0.15; sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation = Vector3(-0.5, -2.4, 0); fill.light_color = Color.html("a8c4ff"); fill.light_energy = 0.25; fill.light_specular = 0.1; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)

# ---------------------------------------------------------------- building

func _put(n: String, p: Vector3, turn := 0.0, stand_in := Vector3.ONE, shop := {}) -> Node3D:
	var m := Kit.piece(n, shop, stand_in); m.position = p; m.rotation.y = turn; add_child(m); return m

## A soft dark patch under furniture: much cheaper than real shadows.
func _shadow(p: Vector3, size: Vector2) -> void:
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = size * 1.5; m.mesh = pm; m.position = p + Vector3(0, 0.008, 0)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new(); g.set_color(0, Color(0.1, 0.05, 0.1, 0.55)); g.set_color(1, Color(0.1, 0.05, 0.1, 0)); g.set_offset(0, 0.45)
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1, 0.5); t.width = 64; t.height = 64
	mat.albedo_texture = t; m.material_override = mat; add_child(m)

func _build() -> void:
	var units: Array = (data.get("shops", []) as Array).duplicate()
	for i in int(data.get("empty", 0)): units.append({})
	if units.size() % 2: units.append({})
	var rows := maxi(2, units.size() / 2)
	z_far = -2.0 - BAY * rows - 16.0
	for i in units.size():
		var f := Front.new(); add_child(f); f.setup(units[i])
		f.position = Vector3(-HALF if i % 2 == 0 else HALF, 0, -6.0 - floorf(i / 2.0) * BAY)
		f.rotation.y = PI / 2 if i % 2 == 0 else -PI / 2
		fronts.append(f)
	# the shell repeats over every bay: bay 0 is the entrance, then the shop rows, then the escalators
	for b in int((z_near - z_far) / BAY):
		var z := z_near - BAY * (b + 0.5)
		_put("gallery_bay", Vector3(0, 0, z), 0.0, Vector3(0.1, 0.1, 0.1)); _put("gallery_bay", Vector3(0, 0, z), PI, Vector3(0.1, 0.1, 0.1))
		_put("roof_bay", Vector3(0, 0, z), 0.0, Vector3(0.1, 0.1, 0.1))
		if b == 0 or b > rows:
			for s: float in [-1.0, 1.0]: _wall(s, z)
	for r in rows + 1:
		for s: float in [-1.0, 1.0]: _pillar(s, -2.0 - BAY * r)
	for e: Array in [[z_near, PI, -0.16], [z_far, 0.0, 0.16]]:
		var w := _put("end_wall", Vector3(0, 0, e[0]), e[1], Vector3(14, 9, 0.2)); var at := w.find_child("sign", true, false) as Node3D
		var l := Kit.label(str(data.get("title", "The Mall")).to_upper(), font, 5.4, 0.6, Color.html("ffd98a"), 1.1)
		l.position = (at.position if at else Vector3(0, 3.7, 0.12)) + Vector3(0, 0, 0.03); w.add_child(l)
	_floor()
	_furniture(rows)

func _wall(s: float, z: float) -> void:
	_put("wall_bay", Vector3(0, 0, z), 0.0 if s < 0 else PI, Vector3(0.1, 0.1, 0.1))

func _pillar(s: float, z: float) -> void:
	_put("pillar", Vector3(s * (HALF - 0.1), 0, z), -s * PI / 2, Vector3(0.6, 4.24, 0.3))

func _floor() -> void:
	var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(HALF * 2 + 0.4, z_near - z_far); m.mesh = pm; m.position = Vector3(0, 0, (z_near + z_far) * 0.5)
	var mat := ShaderMaterial.new(); mat.shader = preload("res://shaders/floor.gdshader")
	var at := PackedVector4Array(); var col := PackedColorArray()
	for f in fronts:
		if f.shop.is_empty() or at.size() >= 16: continue
		at.append(Vector4(f.position.x * 0.86, f.position.z, 0.75 if f.open else 0.35, 0)); col.append(Color.html(f.shop.colors[1]))
	mat.set_shader_parameter("shops", at.size()); at.resize(16); col.resize(16)
	mat.set_shader_parameter("shop_at", at); mat.set_shader_parameter("shop_col", col); m.material_override = mat; add_child(m)

func _furniture(rows: int) -> void:
	var fz := -6.0 - BAY * minf(1, rows - 1)      # the fountain, level with the second row
	_put("fountain", Vector3(0, 0, fz), 0.0, Vector3(5, 0.5, 5)); solids.append(Vector3(0, fz, 2.8)); _shadow(Vector3(0, 0, fz), Vector2(5.4, 5.4))
	for s: float in [-1.0, 1.0]:
		for at: Vector2 in [Vector2(5.4, 4.4), Vector2(3.4, fz - 7.8)]:
			var p := Vector3(s * at.x, 0, at.y)
			_put("planter_palm", p, s * 0.7 + p.z, Vector3(1.5, 3.6, 1.5)); solids.append(Vector3(p.x, p.z, 1.0)); _shadow(p, Vector2(1.7, 1.7))
		_put("bench", Vector3(s * 2.6, 0, fz + 5.0), -s * PI / 2, Vector3(1.9, 0.8, 0.6)); boxes.append(Rect2(s * 2.6 - 0.6, fz + 3.8, 1.2, 2.4)); _shadow(Vector3(s * 2.6, 0, fz + 5.0), Vector2(0.9, 2.1))
		for dz: float in [3.3, -3.6]:
			_put("lamp", Vector3(s * 3.4, 0, fz + dz), 0.0, Vector3(0.2, 3.1, 0.2)); solids.append(Vector3(s * 3.4, fz + dz, 0.45)); _shadow(Vector3(s * 3.4, 0, fz + dz), Vector2(0.6, 0.6))
		_put("planter_low", Vector3(s * 6.2, 0, 1.6), PI / 2, Vector3(2.4, 0.6, 0.8)); boxes.append(Rect2(s * 6.2 - 0.7, 0.1, 1.4, 3.0)); _shadow(Vector3(s * 6.2, 0, 1.6), Vector2(1.0, 2.6))
		_put("bin", Vector3(s * 6.3, 0, -0.6), 0.0, Vector3(0.4, 0.9, 0.4))
		_put("planter_low", Vector3(s * 4.4, 0, z_far + 14.4), 0.0, Vector3(2.4, 0.6, 0.8)); boxes.append(Rect2(s * 4.4 - 1.5, z_far + 13.8, 3.0, 1.2)); _shadow(Vector3(s * 4.4, 0, z_far + 14.4), Vector2(2.6, 1.0))
	var colors := [["0f7f86", "f2b84b"], ["e2608f", "fffaf1"], ["2d2438", "d9a441"]]
	for i in rows: _put("banner", Vector3(0, 8.6, -2.0 - BAY * i), 0.0, Vector3(1.1, 0.1, 0.1), {"colors": colors[i % 3]})
	# escalators at the far end, up to a landing nobody can reach yet
	var ez := z_far + 14.9
	_put("escalator", Vector3(0, 0, ez), 0.0, Vector3(3, 1, 9)); boxes.append(Rect2(-1.9, z_far, 3.8, 15.0)); _shadow(Vector3(0, 0, ez - 5.0), Vector2(3.4, 9))
	_put("landing", Vector3(0, 0, z_far + 3.7), 0.0, Vector3(9.8, 0.3, 0.3))
	_put("cart", Vector3(-4.3, 0, fz - 4.2), 0.9, Vector3(1.8, 2.3, 1.0)); solids.append(Vector3(-4.3, fz - 4.2, 1.35)); _shadow(Vector3(-4.3, 0, fz - 4.2), Vector2(2.1, 1.6))
	_directory(Vector3(4.5, 0, -0.5))

func _directory(p: Vector3) -> void:
	var d := _put("directory", p, -0.8, Vector3(1.3, 2.3, 0.2)); solids.append(Vector3(p.x, p.z, 0.85)); _shadow(p, Vector2(1.4, 0.7))
	var at := d.find_child("face", true, false) as Node3D
	var holder := Node3D.new(); d.add_child(holder)
	holder.position = at.position if at else Vector3(0, 1.3, 0.12)
	holder.rotation.x = -FACE_LEAN
	var y := 0.58
	var h := Kit.label("SHOPS", font, 0.7, 0.13, Color.html("f2b84b")); h.position = Vector3(0, y, 0.02); holder.add_child(h)
	for s: Dictionary in data.get("shops", []):
		y -= 0.18
		var n := Kit.label(s.name + (" (soon)" if s.soon else ""), font, 0.92, 0.1, Color.html("fffaf1")); n.position = Vector3(0, y, 0.02); holder.add_child(n)
		if y < -0.5: break

func _hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(root)
	var box := VBoxContainer.new(); box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -30; box.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(box)
	hint = _text(34); hint.add_theme_font_override("font", font); box.add_child(hint)
	sub = _text(18); box.add_child(sub)
	cross = _text(22); cross.text = "+"; cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER); cross.visible = false; root.add_child(cross)
	fade = ColorRect.new(); fade.color = Color(0.97, 0.93, 0.86, 0); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade)
	_say()

func _text(size: int) -> Label:
	var l := Label.new(); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if size == 18 else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", Color.html("fffaf1"))
	l.add_theme_color_override("font_outline_color", Color.html("2d2438")); l.add_theme_constant_override("outline_size", 10); return l

# ---------------------------------------------------------------- walking

func _process(dt: float) -> void:
	if leaving or (glide and glide.is_running()): return
	var f := Input.get_axis("ui_down", "ui_up"); var s := 0.0
	if Input.is_physical_key_pressed(KEY_W): f = 1.0
	if Input.is_physical_key_pressed(KEY_S): f = -1.0
	if Input.is_physical_key_pressed(KEY_D): s += 1.0
	if Input.is_physical_key_pressed(KEY_A): s -= 1.0
	yaw += Input.get_axis("ui_right", "ui_left") * 2.0 * dt
	var v := Vector3(s, 0, -f).limit_length().rotated(Vector3.UP, yaw) * minf(dt, 0.1) * (6.5 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.8)
	if v != Vector3.ZERO:
		if not _blocked(cam.position + Vector3(v.x, 0, 0)): cam.position.x += v.x
		if not _blocked(cam.position + Vector3(0, 0, v.z)): cam.position.z += v.z
	cam.rotation = Vector3(pitch, yaw, 0)
	_look()
	for front in fronts:     # walking in through an open door is all it takes
		if front.open and front.to_local(cam.position).z < -0.55 and absf(front.to_local(cam.position).x) < 1.2: _enter(front); return

func _blocked(p: Vector3) -> bool:
	if p.z > z_near - 0.7 or p.z < z_far + 0.7: return true
	if absf(p.x) > HALF - 0.55:
		for f in fronts:
			var at := f.to_local(p)
			if f.open and absf(at.x) < 0.8 and at.z < 0.6 and at.z > -1.6: return false
		return true
	for c in solids:
		if Vector2(p.x - c.x, p.z - c.y).length() < c.z: return true
	for r in boxes:
		if r.has_point(Vector2(p.x, p.z)): return true
	for f in fronts:         # the sign-in notice beside a door
		if f.shop.get("signin", false) and p.distance_to(f.to_global(Vector3(1.75, EYE, 0.85))) < 0.6: return true
	return false

func _look() -> void:
	var fwd := -cam.global_basis.z; fwd.y = 0; fwd = fwd.normalized()
	var hit: Front = null; var best := 0.72
	for f in fronts:
		if f.shop.is_empty(): continue
		var to := f.global_position - cam.position; to.y = 0
		if to.length() > 6.5: continue
		var d := fwd.dot(to.normalized())
		if d > best: best = d; hit = f
	if hit != target: target = hit; _say()

func _say() -> void:
	if leaving: return
	var tap := js != null and bool(js.touch)
	if target == null:
		hint.text = ""
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: sub.text = ""
		else: sub.text = "Drag to look, tap a shop to walk to it" if tap else "WASD to walk, click to look around with the mouse, or click a shop to walk to it"
		return
	var s := target.shop; hint.text = s.name
	var go: String = "Opening soon." if s.soon else ("Tap to go in" if tap else "Walk in, or press E") + ": opens " + str(s.host) + (", where you sign in." if s.signin else ".")
	sub.text = str(s.tagline) + "\n" + go

func _unhandled_input(ev: InputEvent) -> void:
	if leaving: return
	if ev is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var k := 0.0023 if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else -0.0035
		yaw -= ev.relative.x * k; pitch = clampf(pitch - ev.relative.y * k, -1.1, 1.2); moved += ev.relative.length()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed: moved = 0.0
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _use()
		elif moved < 12.0:
			var f := _front_at(ev.position)
			if f and f == target: _use()
			elif f: _walk_to(f)
			elif js == null or not bool(js.touch): _capture(true)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_E, KEY_ENTER, KEY_SPACE: _use()
			KEY_ESCAPE: _capture(false)

func _capture(on: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE; cross.visible = on; _say.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and cross and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: cross.visible = false; _say()

func _front_at(p: Vector2) -> Front:
	var o := cam.project_ray_origin(p); var d := cam.project_ray_normal(p); var best := 99.0; var hit: Front = null
	for f in fronts:
		if f.shop.is_empty(): continue
		var r: Variant = AABB(f.position + Vector3(-0.5, 0, -3.7), Vector3(1, 4.4, 7.4)).intersects_ray(o, d)
		if r != null and (r as Vector3).distance_to(o) < best: best = (r as Vector3).distance_to(o); hit = f
	return hit

func _glide(t: Transform3D, secs: float, then: Callable) -> void:
	var from := cam.global_transform
	glide = create_tween(); glide.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	glide.tween_method(func(k: float) -> void: cam.global_transform = from.interpolate_with(t, k), 0.0, 1.0, secs)
	glide.tween_callback(func() -> void: yaw = cam.rotation.y; pitch = cam.rotation.x; then.call())

## Standing `dist` metres out from a front's door, looking at it.
func _facing(f: Front, dist: float) -> Transform3D:
	var p := f.to_global(Vector3(0, EYE, dist))
	return Transform3D(Basis.looking_at(-f.global_basis.z + Vector3(0, 0.09, 0)), p)

func _walk_to(f: Front) -> void:
	var t := _facing(f, 3.6)
	_glide(t, clampf(cam.position.distance_to(t.origin) * 0.16, 0.5, 2.2), func() -> void: target = null)

## You just came out of this shop: stand at its door, looking out and along the hall.
func _outside(id: String) -> void:
	for f in fronts:
		if f.shop.get("id", "") == id:
			cam.position = f.to_global(Vector3(0, EYE, 1.9))
			yaw = f.rotation.y + PI + (0.6 if f.position.x > 0 else -0.6); pitch = 0.02; cam.rotation = Vector3(pitch, yaw, 0); return

func _use() -> void:
	if target and target.open: _enter(target)

func _enter(f: Front) -> void:
	if leaving: return
	leaving = true; hint.text = ""; sub.text = ""; cross.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_glide(_facing(f, -1.4), clampf(cam.position.distance_to(f.position) * 0.2, 0.25, 1.1), func() -> void: pass)
	var t := create_tween(); t.tween_interval(0.35); t.tween_property(fade, "color:a", 1.0, 0.5)
	t.tween_callback(func() -> void: if js: js.go(f.shop.id))

func _on_return(args: Array) -> void:    # the browser's Back button brought this page back as it was
	if glide: glide.kill()
	leaving = false; fade.color.a = 0.0; _outside(str(args[0])); target = null; _say()

func _on_goto(args: Array) -> void:      # used by the tests: stand in front of a shop, or at x, z, turned
	if str(args[0]) == "": cam.position = Vector3(float(args[1]), EYE, float(args[2])); yaw = float(args[3]); pitch = 0.0; return
	for f in fronts:
		if f.shop.get("id", "") == str(args[0]):
			cam.global_transform = _facing(f, float(args[1]) if args.size() > 1 else 3.6); yaw = cam.rotation.y; pitch = cam.rotation.x
