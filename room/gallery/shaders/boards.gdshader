shader_type spatial;
// Pale oak boards, laid along the room.
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = w.xz * vec2(0.55, 5.5); float row = floor(p.y); p.x += hash(vec2(row, 3.0)) * 7.0; vec2 id = vec2(floor(p.x), row); vec2 f = fract(p);
	float near = clamp(1.0 - length(fwidth(p)) * 1.3, 0.0, 1.0);
	vec3 c = mix(vec3(0.72, 0.62, 0.50), vec3(0.82, 0.72, 0.59), hash(id));
	c *= 1.0 - 0.05 * near * sin(f.y * 26.0 + hash(id) * 40.0 + sin(p.x * 5.0 + hash(id) * 9.0) * 1.6);
	vec2 e = min(f, 1.0 - f) * vec2(1.0 / 0.55, 1.0 / 5.5);
	c *= 1.0 - 0.5 * near * (1.0 - smoothstep(0.0, 0.006, min(e.x, e.y)));
	ALBEDO = pow(c, vec3(1.6)); ROUGHNESS = 0.5; SPECULAR = 0.25;
}
