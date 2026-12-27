shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
// A doorway whose room is still loading: neon frames running away into the dark, and a bar that fills.
uniform vec2 size = vec2(2.2, 2.8);
uniform vec4 one : source_color = vec4(1.0, 0.3, 0.85, 1.0);
uniform vec4 two : source_color = vec4(0.2, 0.9, 0.95, 1.0);
uniform float part = 0.0;
uniform float still = 0.0;
uniform float gone = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * size; vec2 half_size = size * 0.5;
	float d = max(abs(p.x) / half_size.x, abs(p.y) / half_size.y);          // 1 at the frame, 0 in the middle
	float depth = 1.0 / max(d, 0.04);
	float run = fract(depth * 2.3 + TIME * 0.45 * (1.0 - still));
	float w = 0.09 + 0.03 * depth; float line = smoothstep(w, 0.0, abs(run - 0.5));
	float which = step(0.5, fract(floor(depth * 2.3 + TIME * 0.45 * (1.0 - still)) * 0.5 + 0.25));
	vec3 glow = mix(one.rgb, two.rgb, which) * mix(1.0, 0.25, still);
	vec3 c = mix(vec3(0.03, 0.012, 0.07), vec3(0.13, 0.05, 0.27), d) + glow * line * smoothstep(0.25, 0.75, d) * 1.1;
	c = mix(c, vec3(0.035, 0.015, 0.075), smoothstep(0.92, 0.80, abs(p.x) / 0.9) * smoothstep(0.62, 0.5, abs(p.y + 0.06)) * 0.85);   // a calm place for the words
	vec2 b = p - vec2(0.0, 0.32); float in_bar = step(abs(b.x), 0.62) * step(abs(b.y), 0.045) * (1.0 - still);
	float rim = step(abs(b.x), 0.645) * step(abs(b.y), 0.07) * (1.0 - still) - in_bar;
	c = mix(c, vec3(0.75, 0.7, 0.85), rim); c = mix(c, b.x < -0.62 + 1.24 * part ? two.rgb * 1.1 : vec3(0.07, 0.04, 0.13), in_bar);
	ALBEDO = c; ALPHA = (1.0 - gone) * step(gone * 1.05 - 0.05, 1.0 - 0.6 * d * gone);
}
