shader_type spatial;
// Herringbone parquet with a bordered rug down the middle.
uniform vec4 rug;              // x0, z0, x1, z1, in the room
uniform float half_width = 4.5;
uniform float z_mid = 0.0;
varying vec2 w;
void vertex() { w = VERTEX.xz + vec2(0.0, z_mid); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float band(float v, float a, float b) { float f = fwidth(v); return smoothstep(a - f, a + f, v) - smoothstep(b - f, b + f, v); }
void fragment() {
	vec2 p = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * w * 7.0;
	vec2 c = floor(p); float m = mod(c.x - c.y, 4.0);
	vec2 id = m < 2.0 ? vec2(c.x - m, c.y) : vec2(c.x, c.y - (m - 2.0));
	vec2 f = m < 2.0 ? vec2((p.x - id.x) / 2.0, fract(p.y)) : vec2(fract(p.x), (p.y - id.y) / 2.0);
	vec2 e = min(f, 1.0 - f) * (m < 2.0 ? vec2(2.0, 1.0) : vec2(1.0, 2.0));
	float near = clamp(1.0 - length(fwidth(p)) * 1.6, 0.0, 1.0);
	vec3 col = mix(vec3(0.38, 0.25, 0.17), vec3(0.50, 0.34, 0.22), hash(id));
	col *= 1.0 - 0.45 * near * (1.0 - smoothstep(0.0, 0.06, min(e.x, e.y)));
	vec2 d2 = min(w - rug.xy, rug.zw - w); float d = min(d2.x, d2.y);
	if (d > 0.0) {
		vec3 r = vec3(0.46, 0.17, 0.18);
		r = mix(r, vec3(0.80, 0.62, 0.30), band(d, 0.10, 0.14) + band(d, 0.34, 0.37));
		float z = abs(fract((d2.x < d2.y ? w.y : w.x) * 2.5) - 0.5) * 0.36 + 0.15;
		r = mix(r, vec3(0.13, 0.22, 0.30), band(d, 0.16, 0.32) * step(d, z + 0.02));
		vec2 q = abs(fract(vec2(w.x, w.y) * 0.9) - 0.5); float dia = q.x + q.y;
		r = mix(r, vec3(0.74, 0.56, 0.30), step(0.42, d) * (band(dia, 0.18, 0.21) + (1.0 - smoothstep(0.05, 0.06, dia))) * 0.8);
		col = r * (0.94 + 0.06 * sin(w.x * 400.0) * near); ROUGHNESS = 0.95;
	} else { ROUGHNESS = 0.42; col *= 0.75 + 0.25 * smoothstep(half_width, half_width - 0.9, abs(w.x)); }
	ALBEDO = pow(col, vec3(1.55)) * 1.35; SPECULAR = 0.3;
}
