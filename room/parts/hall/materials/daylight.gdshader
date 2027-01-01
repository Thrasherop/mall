shader_type spatial;
render_mode specular_disabled;
#include "res://parts/hall/materials/hall.gdshaderinc"
uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D occlusion : filter_linear, repeat_disable;
uniform sampler2D contacts : filter_linear, repeat_disable, hint_default_white;
uniform bool furnished=false;
uniform vec2 extent;
uniform vec2 opening;
uniform float storey;
uniform float roof;
uniform vec3 landings;
uniform float daylight = 1.0;
uniform float after_hours;
uniform sampler2D spill : filter_linear, repeat_disable;
uniform float twilight;
uniform sampler2D pools : filter_linear, repeat_disable;
uniform vec4 stand_a;
uniform vec4 stand_b;
float foot(vec2 p,vec4 stand){
    vec2 q=p-stand.xy;
    vec2 d=abs(vec2(dot(q,stand.zw),dot(q,vec2(-stand.w,stand.z))))-vec2(.575,.24);
    return smoothstep(-.04,.32,length(max(vec2(0.),d)));
}
uniform bool ceiling;
uniform bool stone;
uniform sampler2D detail_map : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 world;
void vertex() {
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
    vec2 p=world.xz;
    vec3 channels=texture(occlusion,p/extent+.5).rgb;
    int layer=clamp(int(round(world.y/storey)),0,2);
    int floor_id=ceiling ? layer-1 : layer;
    float contact=furnished ? texture(contacts,p/extent+.5)[clamp(floor_id,0,2)] : 1.;
    if(ceiling) {
        layer=world.y>roof-storey*.5 ? 2 : layer-1;
        float bounce=channels[layer];
        ALBEDO=texture(finish,UV).rgb*vec3(1.,.934,.86)*bounce;
        EMISSION=vec3(1.,.75,.44)*(.081+max(bounce-.57,0.)*(.50+1.26*(1.-daylight)));
        EMISSION+=after_hours*vec3(1.,.63,.26)*(.052+max(bounce-.58,0.)*.60);
    }else{
        vec3 oak;
        float pale=0.;
        if(stone){
            oak=texture(finish,UV).rgb*vec3(.88,.93,.99);
            oak+=.36*(texture(finish,UV.yx*3.1).g-.743);
        }else{
            // One continuous map, identical stagger in the image and the fine joints.
            vec2 pitch=vec2(64.,256.);
            vec2 course=UV*pitch;
            float row=floor(course.y);
            vec2 q=course-vec2(.5*mod(row,2.),0.);
            vec2 inset=vec2(.03125,.125);
            vec2 pixel=max(fwidth(course),vec2(.00001));
            vec2 edge=fract(q)-.5;
            vec2 margin=.5-abs(edge);
            vec2 adjust=-sign(edge)*min(margin*inset/(pixel*.58),max(inset-margin,vec2(0.)));
            vec2 coord=UV+adjust*(1.-smoothstep(vec2(.02,.07),vec2(.11,.30),pixel))/pitch;
            oak=textureGrad(finish,coord,dFdx(UV),dFdy(UV)).rgb;
            pale=smoothstep(.708,.816,oak.r);
            float seed=fract(dot(floor(q),vec2(.471,.618034)));
            vec2 grain=vec2(.58,1.36);
            vec3 pores=textureGrad(detail_map,p.yx*grain+vec2(seed,seed*.37),dFdx(p.yx)*grain,dFdy(p.yx)*grain).rgb;
            oak*=1.+.32*(pores.g-.68);
            vec2 seams=vec2(.0016,.009);
            vec2 line=(1.-smoothstep(vec2(0.),seams+pixel*.64,.5-abs(edge)))*min(vec2(1.),seams/pixel);
            oak*=1.-.21*max(line.x,line.y);
        }
        float ao=channels[layer];
        if(layer==0) ao*=.46+.54*min(foot(p,stand_a),foot(p,stand_b));
        if(world.y<roof-storey-.1){
            float d=length(abs(p)-landings.xz);
            ao*=.52+.48*smoothstep(.31,1.15,d);
        }
        vec3 eye=normalize(world-CAMERA_POSITION_WORLD);
        vec3 r=reflect(eye,vec3(0.,1.,0.));
        vec2 hit=p+r.xz*(roof+2.-world.y)/max(.01,r.y);
        float sky=1.-smoothstep(.78,1.24,length(hit/opening));
        float truss=abs(fract(hit.y*3.5/opening.y+.5)-.5);
        float sheen=daylight*sky*(.28+.72*smoothstep(.02,.16,truss));
        float rim=pow(1.-clamp(r.y,0.,1.),4.);
        ALBEDO=oak*ao*vec3(1.05,1.05,1.06);
        int above=world.y>roof-1.5*storey ? 2 : layer;
        float pool=texture(pools,p/extent+.5)[above];
        vec3 reflected=mix(vec3(.75,.88,1.),vec3(1.,.46,.25),twilight);
        EMISSION=(vec3(.07,.059,.045)*ao+reflected*sheen*(.09+.21*rim))*(.62+.45*oak.r);
        EMISSION+=ao*oak*vec3(1.,.68,.37)*pool*(.055+.66*(1.-daylight));
        EMISSION+=vec3(.026,.057,.134)*sky*(1.-daylight)*(.43+rim);
        if(hall_ready){
            vec3 env=hall_reflection(world,r,true);
            float polish=stone ? .125+.22*rim : .032+.076*rim;
            ALBEDO*=1.-polish*.57;
            EMISSION+=polish*env*env*(1.14+after_hours*.56);
        }
        if(after_hours>0.){
            float door=texture(spill,p/extent+.5)[layer];
            EMISSION+=after_hours*ao*oak*vec3(1.,.661,.33)*(.73*door+.55*pool+.24*pool*pool);
        }
        if(!stone){
            EMISSION*=mix(.52,.89,smoothstep(.24,.83,oak.r));
            // Diffuse skylight fill without bleaching the lighter oak in full sun.
            ALBEDO*=1.-daylight*.28;
            EMISSION+=ao*oak*mix(vec3(.046,.038,.035),vec3(.244,.228,.203),daylight);
            EMISSION+=daylight*ao*pale*(vec3(.091,.081,.064)
                +smoothstep(.90,.98,oak.r)*vec3(.028,.034,.022));
        }
    }
    ALBEDO*=contact;
    EMISSION*=mix(contact,1.,ceiling?.28:.09);
    ROUGHNESS=.83;
}
