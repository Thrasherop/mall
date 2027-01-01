shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear;
uniform float power = 1.0;
uniform float scan = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p *= 1.0 + 0.035 * dot(p.yx, p.yx) * scan;
	vec2 uv = p * 0.5 + 0.5;
	vec3 c = texture(tex, uv).rgb;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float lines = mix(1.0, 0.86 + 0.14 * sin(uv.y * 900.0), scan * clamp(1.0 - length(dFdy(uv)) * 220.0, 0.0, 1.0));
	float roll = 1.0 + 0.04 * scan * sin(uv.y * 7.0 - TIME * 2.0);
	float vig = 1.0 - 0.35 * scan * dot(p, p) * 0.5;
	ALBEDO = c * inside * lines * roll * vig * power;
}
