shader_type spatial;
// The upper floor: large sand-coloured tiles with small teal squares where four of them meet.
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = w.xz / 0.8; vec2 id = floor(p); vec2 f = fract(p); vec2 e = min(f, 1.0 - f); float px = max(fwidth(p.x), fwidth(p.y));
	vec3 c = mix(vec3(0.83, 0.74, 0.62), vec3(0.88, 0.80, 0.68), hash(id));
	c = mix(c, vec3(0.62, 0.53, 0.43), (1.0 - smoothstep(0.008, 0.012 + px, min(e.x, e.y))) * clamp(1.0 - px * 3.0, 0.0, 1.0));
	c = mix(c, vec3(0.06, 0.42, 0.44), (1.0 - smoothstep(0.13, 0.135 + px, e.x + e.y)) * clamp(1.0 - px * 1.5, 0.0, 1.0));
	ALBEDO = pow(c, vec3(1.7)); ROUGHNESS = 0.45; SPECULAR = 0.3;
}
