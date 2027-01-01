shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
// Broad highlights from the ceiling strips, independent of post-processing.
void fragment(){
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float edge=pow(max(0.,1.-abs(dot(NORMAL,VIEW))),3.);
    float direction=atan(r.x,r.z);
    float white=pow(.5+.5*cos(18.*direction+5.*r.y),16.);
    float sky=clamp(r.y*1.5,0.,1.);
    float bands=abs(fract(r.y*3.0+.18*sin(4.*direction)+.5)-.5);
    float bar=1.-smoothstep(.01,.044,bands);
    vec3 neon=mix(vec3(1.,.29,.77),vec3(.22,.97,1.),.5+.5*sin(direction*5.0));
    ALBEDO=mix(vec3(.29,.36,.64),vec3(.55,.71,.86),sky)+white*.28+neon*bar*.48;
    ALPHA=.118+.37*edge+.078*white+.047*sky+.08*bar;
}
