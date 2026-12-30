shader_type spatial;
// Broad, worn stable planks across the room, swept clean.
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = w.zx * vec2(0.36, 3.6); float row = floor(p.y); p.x += hash(vec2(row, 5.0)) * 9.0; vec2 id = vec2(floor(p.x), row); vec2 f = fract(p);
	float near = clamp(1.0 - length(fwidth(p)) * 1.3, 0.0, 1.0);
	vec3 c = mix(vec3(0.42, 0.31, 0.22), vec3(0.56, 0.43, 0.31), hash(id));
	c *= 1.0 - 0.06 * near * sin(f.y * 20.0 + hash(id) * 40.0 + sin(p.x * 4.0 + hash(id) * 9.0) * 1.8);
	// the gaps between planks: a line of 7 mm, spread over a whole pixel once it is thinner than that, so it fades instead of breaking up
	vec2 e = min(f, 1.0 - f) / vec2(0.36, 3.6), px = fwidth(p) / vec2(0.36, 3.6), wide = max(vec2(0.007), px), much = clamp(vec2(0.007) / px, 0.0, 1.0);
	vec2 gap = (1.0 - smoothstep(wide * 0.5, wide, e)) * much;
	c *= 1.0 - 0.55 * max(gap.x, gap.y);
	ALBEDO = pow(c, vec3(1.6)); ROUGHNESS = 0.7; SPECULAR = 0.2;
}
