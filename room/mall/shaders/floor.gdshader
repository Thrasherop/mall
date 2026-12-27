shader_type spatial;
// Terrazzo with inlaid bands. shop_* add a soft pool of each shop's colour at its door, as a polished floor would.
uniform vec4 shop_at[16];     // x, z, strength, unused
uniform vec4 shop_col[16] : source_color;
uniform int shops = 0;
varying vec2 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float band(float v, float a, float b) {
	float f = fwidth(v);
	return smoothstep(a - f, a + f, v) - smoothstep(b - f, b + f, v);
}

void fragment() {
	vec3 c = vec3(0.93, 0.89, 0.83);
	float close = clamp(1.0 - length(fwidth(w)) * 40.0, 0.0, 1.0);
	vec2 g = w * 34.0;
	vec2 r = h2(floor(g));
	float chip = smoothstep(0.34, 0.20, length(fract(g) - 0.5 - (r - 0.5) * 0.6)) * step(0.35, r.x) * close;
	vec3 chips = r.y < 0.3 ? vec3(0.62, 0.42, 0.36) : (r.y < 0.6 ? vec3(0.55, 0.62, 0.6) : vec3(0.97, 0.93, 0.86));
	c = mix(c, chips, chip * 0.4);
	float ax = abs(w.x);
	float teal = band(ax, 5.55, 5.95);
	float thin = band(ax, 5.2, 5.28) + band(ax, 6.2, 6.28);
	float zig = (abs(fract(w.y / 4.0) - 0.5) * 4.0 - 1.0) * 0.9;
	float coral = band(w.x - zig, -0.16, 0.16);
	float brass = band(w.x - zig, -0.24, -0.2) + band(w.x - zig, 0.2, 0.24);
	float dia = band(abs(fract(w.y / 4.0) - 0.5) * 4.0 + abs(ax - 3.6), -1.0, 0.42);
	c = mix(c, vec3(0.10, 0.45, 0.47), clamp(teal + dia * 0.9, 0.0, 1.0));
	c = mix(c, vec3(0.80, 0.36, 0.48), clamp(coral, 0.0, 1.0) * 0.9);
	c = mix(c, vec3(0.80, 0.60, 0.25), clamp(thin + brass, 0.0, 1.0));
	vec2 t = abs(fract(w + 0.5) - 0.5);
	c *= 1.0 - 0.12 * close * (1.0 - smoothstep(0.0, 0.012 + fwidth(w.x), min(t.x, t.y)));
	c *= 0.72 + 0.28 * smoothstep(7.0, 5.0, ax);
	vec3 e = vec3(0.0);
	for (int i = 0; i < shops; i++) {
		vec2 d = (w - shop_at[i].xy) * vec2(0.42, 0.36);
		e += shop_col[i].rgb * shop_at[i].z * exp(-dot(d, d));
	}
	ALBEDO = c * c;
	EMISSION = e * 0.35;
	ROUGHNESS = 0.24 + 0.2 * chip;
	SPECULAR = 0.55;
}
