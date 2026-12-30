shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never;
// The sky over Salt Lake City, seen through the glass roof: blue by day, red where the sun goes down, stars and a moon at night.
uniform vec3 sun = vec3(0.3, 0.6, 0.7);      // towards the sun, +Z is south, below the horizon at night
varying vec3 dir;

void vertex() { dir = normalize(VERTEX); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 d = normalize(dir); float h = clamp(d.y, 0.0, 1.0), up = degrees(asin(clamp(sun.y, -1.0, 1.0)));
	float day = smoothstep(-8.0, 8.0, up), low = smoothstep(-9.0, 0.0, up) * (1.0 - smoothstep(4.0, 24.0, up)), night = 1.0 - smoothstep(-13.0, -3.0, up);
	float side = 0.5 + 0.5 * dot(normalize(d.xz + vec2(0.0001)), normalize(sun.xz + vec2(0.0001)));      // 1 on the side of the sun
	vec3 c = mix(mix(vec3(0.17, 0.20, 0.38), vec3(0.06, 0.08, 0.20), smoothstep(0.0, 0.7, h)), mix(vec3(0.86, 0.90, 0.95), vec3(0.36, 0.56, 0.80), smoothstep(0.0, 0.55, h)), day);
	c = mix(c, mix(vec3(1.0, 0.58, 0.34), vec3(0.62, 0.42, 0.62), smoothstep(0.05, 0.7, h)), low * mix(0.25, 0.95, side) * (1.0 - 0.55 * h));
	vec2 p = d.xz / max(h, 0.15) * 1.6 + vec2(TIME * 0.006, 0.0);
	float cloud = noise(p) * 0.6 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.1, much = smoothstep(0.52, 0.78, cloud) * smoothstep(0.1, 0.4, h) * 0.75;
	if (night > 0.0) {
		vec2 q = d.xz / (0.35 + h) * 46.0, g = floor(q); float r = hash(g); vec2 at = vec2(hash(g + 7.1), hash(g + 3.7)) * 0.7 + 0.15;
		c += vec3(0.85, 0.9, 1.0) * step(0.80, r) * smoothstep(0.11, 0.0, length(fract(q) - at)) * night * (0.45 + 0.55 * fract(r * 37.0)) * (1.0 - much) * (0.8 + 0.2 * sin(TIME * (1.0 + r * 3.0) + r * 40.0));
		float moon = dot(d, normalize(vec3(-0.35, 0.72, -0.45))); c = mix(c, vec3(0.97, 0.96, 0.88), smoothstep(0.9982, 0.9986, moon) * night); c += vec3(0.20, 0.23, 0.34) * pow(max(moon, 0.0), 90.0) * night;
	}
	c = mix(c, mix(vec3(0.20, 0.23, 0.36), mix(vec3(1.0, 0.97, 0.94), vec3(1.0, 0.72, 0.56), low * side), max(day, low * 0.8)), much);
	if (up > -1.5) c += vec3(1.0, 0.86, 0.6) * pow(max(dot(d, normalize(sun)), 0.0), 260.0) * 0.8 * smoothstep(-1.5, 2.0, up);
	ALBEDO = c * c;
}
