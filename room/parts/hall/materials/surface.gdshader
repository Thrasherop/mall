shader_type spatial;
#include "res://parts/hall/materials/hall.gdshaderinc"
uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kind;
uniform float storey;
uniform float clearance=5.32;
uniform bool joints;
uniform float daylight=1.;
uniform float after_hours;
uniform float twilight;
varying vec3 world;
void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 v=normalize(world-CAMERA_POSITION_WORLD);
    float graze=1.-abs(dot(v,n));
    vec3 base=texture(finish,UV).rgb;
    vec3 diffuse=COLOR.rgb*base;
    vec3 warm=vec3(1.,.70,.41);
    float lamp=1.-daylight;
    float y=fract((world.y+.002)/storey);
    if(kind>=3){
        vec3 r=reflect(v,n);
        float light=.68*pow(max(0.,dot(r,normalize(vec3(-.53,.52,.65)))),8.);
        light+=.48*pow(max(0.,dot(r,normalize(vec3(.68,.27,-.74)))),12.);
        light+=.37*smoothstep(.1,.87,r.y)+.19*smoothstep(.68,.99,cos(9.*atan(r.x,r.z)+r.y*3.));
        if(kind==3 && COLOR.g>COLOR.r){
            EMISSION=vec3(.044,.102,.107)*(.5+light);
        }else if(kind==3){
            vec3 gold=vec3(1.,.74,.38);
            diffuse=mix(diffuse,gold,.17);
            EMISSION=gold*(.07+.48*light+.20*graze*graze)*(.84+.16*daylight);
        }else{
            EMISSION=mix(warm,vec3(.83,.92,1.),daylight)*(.21*light+.18*pow(graze,3.))*(.66+.34*daylight);
        }
        ROUGHNESS=.37;
    }else{
        float grain=texture(finish,UV*3.27+vec2(.31,.73)).g;
        diffuse+=COLOR.rgb*(grain-(kind==0?.95:kind==1?.68:.74))*(kind==0?.79:.47);
        if(kind==0)diffuse*=.928;
        float wash=.32*exp(-13.*abs(y-.786))+.14*exp(-11.*abs(y-.50));
        EMISSION=warm*diffuse*lamp*(.087+wash);
        if(kind==1) EMISSION+=warm*.063*lamp;
        if(after_hours>0.){
            float strip=min(abs(y*storey-2.84),abs(y*storey-3.64));
            float wall=smoothstep(.79,1.,length(world.xz/vec2(19.,28.)));
            float covelight=exp(-abs(y-.89)*28.);
            float wash_head=wall*exp(-strip*6.)*.28;
            EMISSION+=after_hours*vec3(1.,.60,.20)*diffuse*(wash_head+.32*covelight+.07);
        }
        ROUGHNESS=kind==1?.58:.87;
    }
    if(hall_ready && (kind==2 || kind==3)){
        vec3 env=hall_reflection(world,reflect(v,n),kind==2);
        if(kind==2){
            float amount=.071+.19*graze*graze;
            EMISSION+=env*env*amount;
            diffuse*=1.-.48*amount;
        }else{
            vec3 hue=COLOR.g>COLOR.r?vec3(.41,.69,.72):vec3(1.,.79,.47);
            EMISSION=mix(EMISSION,env*hue*(.79+.34*graze),.69);
        }
    }
    if(joints && abs(n.y)<.76){
        float height=y*storey;
        float contact=1.-.28*exp(-height*6.8)-.18*exp(-abs(clearance-height)*5.9);
        diffuse*=contact;
        EMISSION*=mix(contact,1.,.25);
    }
    ALBEDO=diffuse;
}
