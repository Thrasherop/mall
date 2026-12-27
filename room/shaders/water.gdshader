shader_type spatial;
render_mode cull_disabled;
// Ripples on flat water, streaks on falling water. Works from the piece's own position, so it needs no texture.
varying vec3 w;
varying float level;

void vertex() {
	w = VERTEX;
	level = smoothstep(0.6, 0.9, abs(NORMAL.y));
}

void fragment() {
	float a = atan(w.z, w.x);
	float r = length(w.xz);
	float rip = sin(r * 26.0 - TIME * 5.0) * 0.5 + sin(w.x * 9.0 + TIME * 1.7) * sin(w.z * 8.0 - TIME * 1.3) * 0.5;
	float fall = sin(a * 40.0 + sin(w.y * 6.0) * 1.5) * 0.5 + sin(w.y * 14.0 + TIME * 9.0 + a * 11.0) * 0.5;
	float s = mix(fall, rip, level);
	ALBEDO = mix(vec3(0.10, 0.42, 0.50), vec3(0.75, 0.93, 0.95), smoothstep(0.1, 1.0, s) * 0.8);
	ALPHA = mix(0.42 + 0.25 * s, 0.86, level);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
