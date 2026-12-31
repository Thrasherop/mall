extends "geometry.gd"
## Is everything that is drawn joined (kit/join.gd) really fixed? Joins every room as a page would, uses everything in them, and looks
## whether a part that was joined has moved, changed colour, been hidden or gone: visitors would then see the old one, or both.
##   godot --headless --path room --script <here> -- <dist> <arcade dist> <any folder>

const Join := preload("res://kit/join.gd")
var parts: Array = []

func _write(_state: String, _missing: PackedStringArray = []) -> void: pass

func _run() -> void:
	if await _build() == null: return
	var count := 0; var before := 0
	for z: Node3D in host.zones:
		var roots: Array = [z]; for n: Node in z.find_children("*", "Node3D", true, false): if n.has_meta("joins"): roots.append(n)
		for r: Node3D in roots:
			var w := Join.begin(r, host.piece_size(r)); var list: Array = w.todo.map(func(t: Array) -> MeshInstance3D: return t[0]); before += list.size(); while not Join.step(w, 1e6): pass
			count += w.into.size(); for m: MeshInstance3D in list: parts.append([m, m.global_transform, _colours(m), host.get_path_to(m)])
	print("joined %d parts into %d" % [before, count]); if before < 500 or count > before / 3: print("FAIL that is less than expected"); quit(1); return
	# A picture is only fetched in a page, so nothing above would notice that its empty frame was joined.
	var hung := 0; var lost := 0
	for z: Node3D in host.zones: for x: Variant in (z.get("pics") if z.get("pics") is Array else []): hung += 1; lost += int(parts.any(func(q: Array) -> bool: return x.mat in q[2]))
	print("%d pictures hang free" % (hung - lost)); if hung == 0 or lost > 0: print("FAIL %d of %d pictures were joined before they were loaded" % [lost, hung]); quit(1); return
	await _use()

func _colours(m: MeshInstance3D) -> Array: return range(m.mesh.get_surface_count()).map(func(i: int) -> Material: return m.get_active_material(i)) if m.mesh else []

func _use() -> void:
	var used := 0; var bad := {}
	for round_ in 2:                    # twice: what was taken is put down, what was switched is switched back
		for t: Dictionary in host.targets.duplicate():
			if not is_instance_valid(t.node) or str(t.get("id", "")).begins_with("shop:"): continue
			host.busy = false; host.mode = "look"; host.target = t; host.walker.place((t.node as Node3D).to_global(t.at + Vector3(0, 0, 1.2)) * Vector3(1, 0, 1) + Vector3(0, (t.node as Node3D).global_position.y + 0.05, 0), 0.0)
			if t.get("act") and str(t.get("verb", "")) != "": (t.act as Callable).call(); used += 1
			await _wait(0.12); if not host.held.is_empty() and host.held.get("act"): (host.held.act as Callable).call(); await _wait(0.1)
			_look_at_parts(bad, str(t.id)); host.busy = false; if not host.held.is_empty(): host.put_back(); await _wait(0.05)
	for i in 40: await _wait(0.1); _look_at_parts(bad, "afterwards")
	print("used %d things" % used); for k: String in bad: print("FAIL joined, but not fixed: %s (%s)" % [k, bad[k]])
	print("%d wrong" % bad.size() if not bad.is_empty() else "ok   everything that was joined stays as it was"); quit(1 if not bad.is_empty() else 0)

func _look_at_parts(bad: Dictionary, when: String) -> void:
	for p: Array in parts:
		var name_ := str(p[3]).right(90); if bad.has(name_): continue
		if not is_instance_valid(p[0]): bad[name_] = "gone, at " + when; continue
		var m: MeshInstance3D = p[0]; if not m.global_transform.is_equal_approx(p[1]): bad[name_] = "moved, at " + when
		elif _colours(m) != p[2]: bad[name_] = "changed, at " + when
