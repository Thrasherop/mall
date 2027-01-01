shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D finish : source_color, filter_linear_mipmap, repeat_enable;
void fragment(){
    vec3 r=reflect(-VIEW,NORMAL);
    vec3 hit=(INV_VIEW_MATRIX*vec4(VERTEX+r*min(5.,2.8/max(.2,abs(r.x))),1.)).xyz;
    float fr=pow(1.-abs(dot(NORMAL,VIEW)),4.);
    float lintel=smoothstep(2.65,2.75,hit.y)-smoothstep(2.8,2.89,hit.y);
    float spot=smoothstep(.92,1.,cos(hit.z*2.28))*smoothstep(2.7,2.98,hit.y);
    vec3 col=texture(finish,UV).rgb;
    ALBEDO=mix(col*.71,vec3(1.,.89,.66),clamp(spot+lintel,0.,1.));
    ALPHA=.065+.31*fr+.2*lintel+.13*spot;
}
