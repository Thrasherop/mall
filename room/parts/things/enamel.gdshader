shader_type spatial;
uniform sampler2D finish:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float daylight=1.;
uniform bool stand=false;
uniform vec3 front_row=vec3(1.);
uniform vec3 back_row=vec3(1.);
varying vec3 local;
void vertex(){local=VERTEX;}
float shadow(vec2 q, float x, float z){
    vec2 d=(q-vec2(x,z))*vec2(5.9,7.2);
    return 1.-smoothstep(.28,1.,dot(d,d));
}
void fragment(){
    vec3 c=COLOR.rgb;
    if(OUTPUT_IS_SRGB)c=pow(max(c,vec3(0.)),vec3(.45455));
    vec3 view=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 r=reflect(-view,n);
    float shine=smoothstep(.992,1.,cos(9.*atan(r.x,r.z)+r.y*1.5))*.035;
    float rim=pow(1.-abs(dot(n,view)),3.);
    float dust=texture(finish,UV).r;
    vec3 pool=vec3(0.);
    if(stand && local.y>1.0){
        float q=min(abs(local.x+.426),abs(local.x-.286));
        float spot=1.-smoothstep(.0,.53,length(vec2(q,local.z))*.75);
        pool=vec3(1.,.66,.32)*(.14+.44*(1.-daylight))*spot;
        if(local.y<1.18 && local.z>-.245){
            vec2 uv=local.xz;
            float dark=local.z>.0005 ? dot(front_row,vec3(shadow(uv,-.43,.116),shadow(uv,-.106,.115),shadow(uv,.209,.113))) : dot(back_row,vec3(shadow(uv,-.415,-.109),shadow(uv,-.095,-.12),shadow(uv,.216,-.111)));
            c*=1.-.47*dark;
        }
    }
    ALBEDO=c*(.78+.22*dust);
    ROUGHNESS=.46;
    EMISSION=(.075*rim+shine+vec3(.013,.022,.02)*smoothstep(-.15,.7,r.y)+.12*c*(1.-daylight))+c*pool;
}
