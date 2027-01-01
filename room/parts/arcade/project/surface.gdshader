shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D paint : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D spill : source_color,repeat_disable,filter_linear;
uniform int finish;
varying vec3 local;
varying vec3 n;
void vertex(){
    local=VERTEX;
    n=NORMAL;
}
void fragment(){
    vec3 col=texture(paint,UV).rgb;
    vec3 tint=COLOR.rgb;
    if(OUTPUT_IS_SRGB)tint=pow(tint,vec3(1./2.2));
    col*=tint;
    if(finish==1){
        vec3 light=texture(spill,(local.xz+vec2(14.,23.))/28.).rgb;
        col=col*(.26+min(1.,2.8*light.b)*.46+light*.91)+light*.46;
    }
    if(finish==2){
        float edge=clamp(min(mod(local.y,6.),5.32-mod(local.y,6.))*2.,0.,1.);
        col*=.65+.35*edge;
    }
    if(finish==3){
        float v=abs(fract((local.z+2.32)/3.63+.5)-.5);
        float u=abs(fract(local.x/3.5)-.5);
        float amount=exp(-v*v*36.-u*u*4.);
        col=col*.72+amount*vec3(.16,.066,.215);
    }
    if(finish==4){
        float facing=abs(dot(n,normalize(vec3(.31,.89,.48))));
        float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
        col=col*(.57+.43*facing)*vec3(.98,.86,1.)+vec3(.056,.028,.122)*rim;
    }
    if(finish==5)col=col*1.1+vec3(.04);
    ALBEDO=col;
}
