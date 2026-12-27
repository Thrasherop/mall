shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never;
// A golden-hour sky with a few slow clouds, seen through the glass roof.
varying vec3 dir;

void vertex() { dir = normalize(VERTEX); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float h = clamp(dir.y, 0.0, 1.0);
	vec3 c = mix(vec3(1.0, 0.70, 0.42), vec3(0.36, 0.56, 0.80), smoothstep(0.0, 0.55, h));
	vec2 p = dir.xz / max(h, 0.15) * 1.6 + vec2(TIME * 0.006, 0.0);
	float cloud = noise(p) * 0.6 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.1;
	c = mix(c, vec3(1.0, 0.93, 0.86), smoothstep(0.52, 0.78, cloud) * smoothstep(0.1, 0.4, h) * 0.75);
	ALBEDO = c * c;
}
