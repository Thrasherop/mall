shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
void fragment() {
    // Analytic reflection of the atrium transoms, clerestory and roof lights.
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    float u=atan(r.x,r.z)*2.865;
    float v=2.75*r.y+.13*cos(6.283*u/9.);
    float beam=smoothstep(.425,.48,abs(fract(u)-.5));
    float soffit=smoothstep(.32,.43,abs(fract(v)-.5));
    float sky=smoothstep(.16,.49,r.y);
    float sheen=pow(.5+.5*cos(12.56*u+3.*v),9.)*.32;
    float band=smoothstep(.36,.43,r.y+.15*r.x)*(1.-smoothstep(.47,.57,r.y+.15*r.x));
    vec3 hue=mix(vec3(.24,.49,.51),vec3(.83,.94,1.),sky);
    hue=mix(hue,vec3(1.,.907,.72),soffit*.5);
    float dark=beam*.38+soffit*.18;
    ALBEDO=hue*(1.-dark)+sheen*.46+band*.25;
    ALPHA=clamp(.126+edge*.4+sky*.082+sheen*.26+soffit*.026+band*.114,.1,.63);
}
