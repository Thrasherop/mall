shader_type spatial;
render_mode unshaded;
uniform sampler2D artwork:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float daylight=1.;
void fragment(){
    vec3 ink=texture(artwork,UV).rgb;
    ALBEDO=ink*mix(vec3(1.,.87,.69),vec3(1.,.985,.96),daylight);
}
