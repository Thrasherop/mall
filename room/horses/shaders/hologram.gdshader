shader_type spatial;
render_mode cull_disabled;
// The sculpture itself in plain clay, so its anatomy can be judged, with a cool edge of light. It builds up from below when it arrives.
uniform float part = 0.0;
uniform float high = 1.0;
varying float y;
void vertex() { y = VERTEX.y / max(high, 0.01); }
void fragment() {
	float cut = part * 1.1; if (y > cut) discard;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0), line = part < 1.0 ? smoothstep(0.05, 0.0, cut - y) : 0.0;
	ALBEDO = vec3(0.52, 0.465, 0.395); ROUGHNESS = 0.72; SPECULAR = 0.3;
	EMISSION = vec3(0.30, 0.78, 0.95) * (rim * 0.32 + line * 2.0);
}
