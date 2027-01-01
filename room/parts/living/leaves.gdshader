shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform bool distant=false;
uniform float daylight=1.;
uniform float drift=.009;
varying float haze;
void vertex(){
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float t=TIME*1.36+dot(wp,vec3(1.03,.79,.62));
    VERTEX.x+=drift*sin(t)*(.22+.78*(1.-fract(UV.y*2.)));
    haze=distant ? (.16+.58*smoothstep(12.,42.,distance(CAMERA_POSITION_WORLD,wp))) : 0.;
}
void fragment(){
    vec4 c=texture(sheet,UV);
    ALPHA=c.a;
    ALPHA_SCISSOR_THRESHOLD=.39;
    ALBEDO=c.rgb*COLOR.rgb*(1.-haze);
    EMISSION=haze*mix(vec3(.064,.102,.166),vec3(.61,.747,.778),daylight);
    ROUGHNESS=.91;
}
