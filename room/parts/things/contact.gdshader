shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
    vec2 p=abs(UV*2.-1.);
    float d=mix(length(p),length(max(p-vec2(.48),vec2(0.)))+.48,COLOR.r);
    float shade=1.-smoothstep(.40,1.,d);
    ALBEDO=vec3(.084,.047,.016);
    ALPHA=shade*COLOR.g;
}
