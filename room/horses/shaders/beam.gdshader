shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The projector's light: barely there, strongest near the pad.
void fragment() {
	float side = pow(abs(dot(NORMAL, VIEW)), 1.5), band = 0.9 + 0.1 * sin(UV.y * 60.0 - TIME * 1.6);
	ALBEDO = vec3(0.35, 0.80, 1.0); ALPHA = 0.055 * side * band * mix(0.45, 1.3, UV.y);
}
