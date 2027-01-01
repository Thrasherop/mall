shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float power;
void fragment(){
    float r=length(UV*2.-1.);
    float halo=pow(max(0.,1.-r),3.2);
    float core=1.-smoothstep(.027,.075,r);
    ALBEDO=vec3(1.,.64,.26)*(halo*.62+core*1.48);
    ALPHA=power*COLOR.r;
}
