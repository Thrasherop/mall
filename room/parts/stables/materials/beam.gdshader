shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never;
varying vec3 q;
void vertex(){q=VERTEX;}
void fragment(){
    float h=clamp((q.y-.25)/3.09,0.,1.);
    float side=pow(1.-abs(dot(VIEW,NORMAL)),3.);
    float shaft=.044+.098*side+.074*exp(-h*11.)+.151*exp((h-1.)*11.);
    float ripple=.83+.17*sin(atan(q.x,q.z)*28.+h*2.);
    ALBEDO=vec3(.235,.758,1.);
    ALPHA=shaft*ripple*.54;
}
