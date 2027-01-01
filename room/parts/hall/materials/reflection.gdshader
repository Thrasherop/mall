shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://parts/hall/materials/hall.gdshaderinc"
uniform int family=0;
uniform sampler2D finish: source_color,filter_linear_mipmap,repeat_enable;
uniform float roof;
uniform float storey;
uniform vec2 extent;
uniform float daylight = 1.0;
uniform float twilight;
varying vec3 world;
void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 v=normalize(world-CAMERA_POSITION_WORLD);
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 r=reflect(v,n);
    float fr=pow(max(0.,1.-abs(dot(v,n))),hall_ready?3.5:4.);
    vec3 glass=texture(finish,UV).rgb;
    if(hall_ready){
        vec3 env=hall_reflection(world,r,false);
        float sun=1.-hall_phase*.5;
        float gleam=smoothstep(.54,.96,dot(env,vec3(.38,.48,.14)));
        vec3 tint=family==1 ? vec3(.24,.55,.59) : glass*vec3(.46,.72,.77);
        env=max(vec3(0.),(env-.34)*1.21+.34);
        bool railing=family==0 && length(world.xz/hall_size.xz)<.90;
        float share=family==1 ? .68 : railing ? .60 : .84;
        ALBEDO=mix(tint*(.43+.57*sun),env,share)+vec3(.022,.048,.056);
        ALPHA=clamp((family==1?.157:family==2?.162:railing?.178:.231)+fr*.39+gleam*(railing?.05:.142),.1,.61);
        if(abs(n.y)>.60 && family==0){
            ALBEDO=mix(glass*(.12+.88*sun),env,.39);
            ALPHA=.07+.15*fr;
        }
    }else{
    // Intersect the reflected ray with a simplified elliptical shop line.
    vec2 p=2.*world.xz/extent,d=2.*r.xz/extent;
    float b=dot(p,d),a=max(.00001,dot(d,d));
    float t=(sqrt(max(0.,b*b-a*(dot(p,p)-1.)))-b)/a;
    vec3 hit=world+t*r;
    float az=atan(hit.z,hit.x);
    float y=fract(hit.y/storey);
    float detail=1.-smoothstep(.006,.028,fwidth(az)+.24*fwidth(hit.y/storey));
    float band=(smoothstep(.77,.87,y)-smoothstep(.96,1.,y))*detail;
    float frames=abs(fract(az*8.276)-.5);
    float window=mix(.83,smoothstep(.0,.12,frames),detail);
    float spot=detail*smoothstep(.85,.998,sin(az*44.))*smoothstep(.81,.91,y)*(1.-smoothstep(.91,.99,y));
    vec3 env=mix(vec3(.11,.22,.24),vec3(.45,.61,.65)+.098*cos(az*18.)*detail,window);
    env*=.36+.64*daylight;
    env+=vec3(1.,.78,.48)*(band*.41+spot*(1.45-.77*daylight));
    env=mix(env,mix(vec3(.87,.94,1.)*(.17+.83*daylight),vec3(1.,.57,.32),twilight),smoothstep(roof-.5,roof+1.,hit.y));
    env=mix(vec3(.65,.54,.41)*(.48+.52*daylight),env,smoothstep(-.5,.9,hit.y));
    ALBEDO=mix(glass*vec3(.44,.71,.74),env,.76);
    ALPHA=.16+.41*fr+.08*band+.074*(1.-window)+.16*spot;
    if(abs(n.y)>.60){
        ALBEDO=glass*(.10+.90*daylight);
        ALPHA=.072+.16*fr;
    }
    }
    // When looking through the car and shaft together, keep both layers
    // clear. Restore the hall panorama gradually on the approach.
    if(family==1){
        float far_glass=smoothstep(2.5,5.75,distance(world,CAMERA_POSITION_WORLD));
        ALBEDO=mix(vec3(.22,.39,.41)*(1.-.26*hall_phase),ALBEDO,.18+.82*far_glass);
        ALPHA=mix(.024+.044*fr,ALPHA,far_glass);
    }
}
