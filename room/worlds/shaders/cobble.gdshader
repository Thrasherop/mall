shader_type spatial;
// Stone blocks on a quarter-metre grid, each a slightly different grey.
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = w.xz * 2.0, id = floor(p), f = fract(p); vec2 q = floor(w.xz * 16.0); float px = length(fwidth(p));
	float near = clamp(1.0 - px * 1.6, 0.0, 1.0);
	vec3 c = mix(vec3(0.33, 0.31, 0.31), vec3(0.43, 0.41, 0.40), hash(id)); c *= 1.0 + 0.16 * near * (hash(q) - 0.5);
	vec2 e = min(f, 1.0 - f); c *= 1.0 - 0.35 * near * (1.0 - smoothstep(0.0, 0.035, min(e.x, e.y)));
	ALBEDO = pow(c, vec3(1.5)); ROUGHNESS = 0.9; SPECULAR = 0.15;
}
