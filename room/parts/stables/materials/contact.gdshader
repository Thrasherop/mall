shader_type spatial;
render_mode unshaded,depth_draw_never;
varying float pad;
void vertex(){pad=INSTANCE_CUSTOM.r;}
void fragment(){
    vec2 q=abs(UV*2.-1.);
    float d=pad>.5?length(q):length(max(q-.38,vec2(0.)))+.34;
    ALBEDO=vec3(.051,.023,.009);
    ALPHA=.61*(1.-smoothstep(.4,.97,d));
    if(pad>.5){
        ALPHA=.68*(1.-smoothstep(.64,.95,d));
        ALBEDO=mix(ALBEDO,vec3(.14,.46,.55),.41*smoothstep(.67,.841,d));
    }
}
