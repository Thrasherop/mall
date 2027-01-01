extends "res://parts/library/library.gd"
## The public library: the live room's own script, fitted to the new reading room by the maker of its models. Here only how it sits in the mall.

const Shapes := preload("res://shapes.gd")
func inside(p: Vector3) -> bool: return absf(p.x) < HALF + 0.4 and p.z < 4.7 and p.z > -BAY * bays - 0.2 and p.y > -1.0 and p.y < 5.3
func build(h: Node3D, d: Dictionary) -> void:
	super(h, d); for k: String in swatches: Shapes.even(swatches[k])
	hour = hour
func _show() -> void: host.hall.sight.show(self, host.hall.sight.sees("library 1", host.walker.cam.global_position))
## Drawn for whoever is in it or before its front; its lamps only from nearby.
func watch(p: Vector3, here: bool) -> void:
	_show(); var near := here or p.length() < 26.0; for l: Array in lights: if l[0].visible != near: l[0].visible = near
