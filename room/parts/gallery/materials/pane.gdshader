shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D surface : source_color,filter_linear_mipmap,repeat_enable;
uniform float daylight=1.;
uniform mat4 local_from_world;
void fragment(){
    vec3 p=(local_from_world*INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 r=normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    vec3 hit=p+r*min(24.,10./max(.18,abs(r.z)));
    float band=smoothstep(4.6,5.1,hit.y)-smoothstep(5.5,5.84,hit.y);
    float pier=1.-smoothstep(.03,.065,abs(fract(hit.x/8.23)-.5));
    float fr=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
    vec3 c=texture(surface,UV).rgb;
    ALBEDO=c*mix(.22,.76,daylight)+pier*.16+band*vec3(.47,.35,.23);
    ALPHA=.109+.34*fr+.068*pier+.13*band;
}
