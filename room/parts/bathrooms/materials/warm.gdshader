shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D wood:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D porcelain:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D reed:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D plaster:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D marl:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D silver:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D dark_metal:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D enamel:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D badge:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D detail:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bounce:filter_linear,repeat_disable;
uniform sampler2D views:source_color,filter_linear_mipmap,repeat_disable;
varying flat int finish;
uniform mat4 room_from_world;
varying vec3 room;
varying vec3 norm;
varying vec3 eye;
void vertex(){
    room=(room_from_world*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    norm=mat3(room_from_world)*MODEL_NORMAL_MATRIX*NORMAL;
    eye=(room_from_world*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
    finish=int(UV2.x+.5);
    if(finish==0){
        UV+=fract(MODEL_MATRIX[3].xz*.353);
    }
}
float sq(float x){return x*x;}
float fall(float d){return exp(-abs(d));}
vec3 glass(vec3 n,vec3 ray){
    // Reproject onto an approximate wall around the washstand, then the nearest atlas face.
    bool family=room.z < -15.;
    vec3 right=vec3(-n.z,0.,n.x);
    float dist=family?4.6:10.;
    float along=dot(right,room-vec3(0.,1.65,family?-17.9:-8.25));
    float f=max(dot(ray,n),.04);
    vec3 r=vec3(dot(ray,right)+along*f/dist,ray.y+(room.y-1.65)*f/dist,f);
    float k=clamp(floor(atan(r.x,r.z)*.95492966+.5),-1.,1.);
    float a=k*1.04719755;
    vec2 t=vec2(r.x*cos(a)-r.z*sin(a),-r.y)/max(.03,r.z*cos(a)+r.x*sin(a));
    vec2 uv=t*.639971+.5;
    vec2 idx=vec2(1.+k,family?2.:(room.x>0.?0.:1.));
    vec3 image=textureLod(views,(idx+clamp(uv,vec2(.016),vec2(.984)))/3.,1.12).rgb;
    image=mix(image,vec3(.64,.68,.7),smoothstep(.65,1.24,abs(t.y))*.78);
    return image*vec3(.72,.8,.83)+vec3(.085,.108,.121)+vec3(.052)*fall((r.x+r.y*.44-.17)*7.);
}
void fragment(){
    vec3 n=normalize(norm);
    vec3 v=normalize(eye-room);
    vec3 r=reflect(-v,n);
    vec3 tex=vec3(1.);
    if(finish==0)tex=texture(wood,UV).rgb;
    else if(finish==1)tex=texture(marl,UV).rgb;
    else if(finish==2)tex=texture(porcelain,UV).rgb;
    else if(finish==3)tex=texture(silver,UV).rgb;
    else if(finish==6)tex=texture(reed,UV).rgb;
    else if(finish==7)tex=texture(plaster,UV).rgb;
    else if(finish==8)tex=texture(enamel,UV).rgb;
    else if(finish==9)tex=texture(badge,UV).rgb;
    else if(finish==11)tex=texture(detail,UV).rgb;
    vec3 pigment=pow(max(COLOR.rgb,vec3(.0001)),vec3(.56));
    vec3 c=tex*pigment;
    if(finish==3 && COLOR.g<.06)c=texture(dark_metal,UV).rgb*vec3(.78,.78,.74)*clamp(COLOR.g*24.,.29,1.);
    vec2 p=room.xz;
    vec2 st=(p+vec2(20.,23.))*vec2(24.,32.)/vec2(1024.,832.);
    vec3 bake=texture(bounce,st).rgb;
    float y=room.y;
    float floor_occlusion=1.-bake.r*.77*fall(y*3.6)-.22*bake.b*fall(y*1.8);
    float rim=1.-.32*fall(y*5.)*(1.-max(n.y,0.))-.14*fall((5.32-y)*4.);
    float up=max(0.,n.y);
    float face=dot(n,normalize(vec3(.48,.81,.33)));
    float shade=.84+.15*face+.12*up+.23*min(n.y,0.);
    float sink=fall(1.75*max(0.,abs(p.y+8.25)-4.22)+abs(abs(p.x)-.28)*2.1);
    float arch=fall((length(vec2(mod(p.y+8.25,1.0625)-.53125,max(y-1.844,0.)))-.412)*12.);
    float cove=fall((y-4.86)*3.)+.4*fall((y-2.22)*6.);
    float pools=bake.g*(.245+.55*sq(y/5.32));
    vec3 amber=vec3(1.,.82,.6);
    vec3 lit=vec3(.858,.857,.871)*shade+amber*(pools+cove*.26+sink*(.22+.63*arch)*smoothstep(.88,1.22,y)*(1.-smoothstep(2.34,2.81,y)));
    vec3 result=c*lit*rim*floor_occlusion;
    // Penumbra under the pelmet, door bevels and ceiling bounce.
    if (finish==0){
        result*=1.-.21*fall(y*2.)-.14*fall((y-2.1)*6.);
        result+=amber*.067*fall((y-1.72)*1.52);
    }
    float shine=pow(max(0.,r.y),9.)+.57*pow(max(0.,dot(r,normalize(vec3(-.52,.54,-.62)))),18.);
    float fres=pow(1.-max(0.,dot(n,v)),4.);
    if(finish==1){
        result+=vec3(.84,.86,.91)*(.04+.17*fres)*(.26+bake.g)*floor_occlusion;
        vec3 point=room+r*max(0.,(3.35-room.y)/max(.05,r.y));
        vec2 u=vec2(abs(point.x),point.z);
        float d=min(min(distance(u,vec2(5.28,-5.44)),distance(u,vec2(6.52,-11.11))),distance(u,vec2(10.43,-12.72)));
        result+=amber*.115*fall(sq((d-.8)*1.72))*floor_occlusion;
    }else if(finish==2||finish==6||finish==7||finish==11){
        result+=vec3(.054,.052,.049)*shine+vec3(.026)*fres;
    }else if(finish==3){
        result*=.85+.14*r.y;
        result+=vec3(1.,.94,.85)*(.187*shine+.11*fres+.083*fall((r.y-.27)*15.));
    }else if(finish==4){
        result=vec3(1.,.88,.61);
    }else if(finish==5){
        result=glass(n,r);
    }
    vec3 hot=max(result-vec3(.855),vec3(0.));
    if (finish!=4)result=result-hot+hot/(1.+hot*5.7);
    ALBEDO=result;
}
