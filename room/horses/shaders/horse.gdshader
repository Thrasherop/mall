shader_type spatial;
render_mode cull_disabled;
// A painted horse. Its colours are in the points; the picture adds what is finer than those, such as the eyes.
uniform sampler2D picture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float paint = 1.0;
void fragment() {
	vec3 c = mix(vec3(0.60, 0.59, 0.57), COLOR.rgb * texture(picture, UV).rgb, paint); if (!OUTPUT_IS_SRGB) c = pow(c, vec3(2.2));
	ALBEDO = c; ROUGHNESS = 0.5; SPECULAR = 0.35; EMISSION = c * 0.14;
}
