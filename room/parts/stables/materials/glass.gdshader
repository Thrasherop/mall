shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float daylight=1.;
uniform float twilight=0.;
uniform mat4 local_from_world;
void fragment(){
    vec3 p=(local_from_world*INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 r=normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    vec3 hit=p+r*min(19.,8./max(.19,abs(r.z)));
    float stripe=1.-smoothstep(.22,.45,abs(hit.y-5.12));
    float pier=1.-smoothstep(.023,.05,abs(fract(hit.x/8.23)-.5));
    float fr=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
    ALBEDO=mix(vec3(.132,.179,.19),vec3(.588,.766,.799),daylight)+.20*pier+.33*stripe+twilight*vec3(.3,.141,.05);
    // A lit cornice and tall windows opposite, softened as in the hall.
    float cornice=1.-smoothstep(.026,.10,abs(hit.y-3.49));
    float bays=1.-smoothstep(.21,.31,abs(fract((hit.x-.11*hit.y)/5.25)-.5));
    float pane=bays*smoothstep(.28,2.4,hit.y)*(1.-smoothstep(3.,3.4,hit.y));
    ALBEDO+=vec3(.176,.18,.199)*pane*daylight+vec3(.57,.42,.21)*cornice;
    ALPHA=.144+.34*fr+.116*pier+.166*stripe+.083*pane*daylight+.084*cornice;
}
