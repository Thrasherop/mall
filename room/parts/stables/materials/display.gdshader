shader_type spatial;
render_mode unshaded;
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform mat4 local_from_world;
uniform float daylight=1.;
uniform float twilight=0.;
varying vec3 p;
varying vec3 q;
varying flat float state;
void vertex(){
    p=(local_from_world*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    q=VERTEX;
    state=INSTANCE_CUSTOM.r;
}
float bell(float x){return exp(-x*x);}
// Polished gold reflects a fixed pattern of warm timber, bright lamps and a high window.
// Vary it with the eye and the bay. Only the fine flutes fade as they become subpixel.
vec3 polished_gold(vec3 n,vec3 r,float grazing,float grain){
    vec2 tangent=normalize(vec2(n.z,-n.x));
    float x=dot(q.xz,tangent);
    float side=dot(r.xz,tangent);
    float bay=4.*abs(fract(dot((p-q).xz,vec2(.127,.118)))-.5)-1.;
    float phase=189.*x;
    float ribs=smoothstep(.168,.193,q.y)*(1.-smoothstep(.573,.600,q.y));
    ribs*=1.-smoothstep(.08,.48,min(abs(n.x),abs(n.z)));
    ribs*=1.-smoothstep(.95,3.,fwidth(phase));
    float bend=ribs*sin(phase);
    float flute=cos(phase-.91*side-.83);
    // The reflection turns over each rib. Keep the reflected horizon soft across it.
    float h=q.y+.27*(r.y+.4)+.045*side+(.12*side-.083)*x+.17*x*x+.005*bend+.05*bay;
    float u=2.27*x+.85*side+.54*(h-.4)+.19*bay;
    float rail=1.-smoothstep(.008,.097,abs(h-.369));
    float rail_light=1.-smoothstep(.001,.027,abs(h-.447));
    float window=1.-smoothstep(.0,.39,abs(u+.385+.117*bend));
    float post=1.-smoothstep(.02,.204,abs(u-.205+.076*bend));
    float strip=1.-smoothstep(.009,.068,abs(u-.53+.097*bend));
    float rim=1.-smoothstep(.001,.01,min(abs(q.y-.178),abs(q.y-.591)));
    float power=.477+.071*daylight+(.201+.114*daylight)*window-.152*post+.442*strip;
    power+=ribs*(.177*flute+.256*smoothstep(.77,.99,flute)-.051*smoothstep(.76,1.,-flute));
    power+=(.233+.107*window)*rail_light-.244*rail+.236*rim+.216*grazing;
    power-=.17*(1.-smoothstep(.15,.278,q.y))+.20*smoothstep(.776,.828,q.y);
    power-=.148*(1.-smoothstep(.004,.028,abs(q.y-.641)));
    power+=.39*(grain-.91);
    // Amber shadow, saturated gold, pale champagne, then a near-white specular core.
    vec3 c=mix(vec3(.227,.084,.019),vec3(1.,.716,.213),clamp(1.409*power,0.,1.));
    c+=vec3(.0,.269,.441)*smoothstep(.665,1.054,power);
    c+=vec3(.0,.015,.258)*smoothstep(1.,1.35,power);
    return c;
}
void fragment(){
    vec3 n=normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 r=normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    int kind=int(floor(UV.x));
    vec3 grain=texture(atlas,UV).rgb;
    vec3 tone=OUTPUT_IS_SRGB? pow(max(COLOR.rgb,vec3(.0001)),vec3(.49)):COLOR.rgb;
    float opening=smoothstep(-6.5,1.6,p.z);
    vec3 sun=mix(vec3(1.,.968,.913),mix(vec3(.54,.48,.45),vec3(1.),daylight),opening);
    sun+=twilight*opening*vec3(.18,.069,.02);
    float grazing=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
    float diffuse=.87+.135*n.y+.068*n.z+.064*n.x;
    float light=.77+.23*smoothstep(.0,.21,p.y);
    float lamp=bell((abs(q.x)-1.255)*3.2)*bell((q.y-2.07)*2.7);
    if(p.z>1.1){
        sun+=vec3(.68,.436,.172)*lamp;
        sun+=vec3(.38,.22,.081)*bell((q.y-2.67)*5.)*bell((abs(q.x)-2.405)*.9);
    }
    vec3 c=grain*tone*sun*diffuse*light;
    if(kind==2 && state>.74){
        c=polished_gold(n,r,grazing,grain.g)*tone;
    } else if(kind==1 || kind==2){
        float horizontal=bell((r.y+.36)*5.5)+.52*bell((r.y-.45)*9.);
        float stripe=bell((r.x+.41-.28*r.y)*6.)+.65*bell((r.x-.57-.21*r.y)*8.);
        float shine=.32*horizontal+.48*stripe+.48*grazing;
        if(kind==1){
            c=c*(.89+.3*shine)+vec3(1.,.875,.637)*shine*.32;
        } else {
            // Rolled lacquered flutes below the plaques, with derivative fade.
            float x=abs(n.x)>.7?q.z:q.x;
            float phase=x*189.;
            float groove=.5+.5*cos(phase);
            float panel=smoothstep(.168,.193,q.y)*(1.-smoothstep(.573,.6,q.y));
            panel*=1.-smoothstep(1.1,3.2,fwidth(phase));
            float form=1.-panel*(.113*groove+.09*pow(groove,5.));
            float edge=bell((q.y-.178)*210.)+bell((q.y-.591)*210.);
            form+=.16*edge;
            form*=.78+.22*smoothstep(.145,.32,q.y);
            form*=1.-.21*smoothstep(.78,.829,q.y);
            form*=.96-.2*bell((q.y-.637)*54.);
            vec3 base=vec3(.44,.375,.30);
            vec3 spec=vec3(.078,.056,.035);
            if(state>.24){
                base=vec3(.065,.29,.703);
                spec=vec3(.148,.222,.321);
            }
            c=(base*grain*diffuse*1.13+spec*shine)*form*sun*tone;
        }
    }
    if(kind==3)c=1.07*tone+vec3(.025);
    if(kind==4 || kind==5){
        float radius=kind==4?.844:.655;
        float d=length(q.xz)/radius;
        float a=atan(q.x,q.z);
        float edge=abs(d-.921);
        float blur=max(.003,fwidth(d));
        float glow=bell(edge*9.)+.52*bell(edge*3.5);
        float core=1.-smoothstep(.012,.024+blur,edge);
        float track=1.-smoothstep(.002,.005+blur,abs(d-.755));
        float hashmark=smoothstep(.89,.99,cos(48.*a))*bell((d-.803)*68.);
        vec3 cyan=vec3(.233,.786,.967);
        c=vec3(.046,.124,.154)*grain+cyan*(.27*glow+.39*core+.24*track+.56*hashmark);
        c+=vec3(.55,.56,.51)*core;
        c+=cyan*(kind==5?.32:.095)*bell(d*2.4);
    }
    if(kind==6)c=vec3(.042,.103,.118)*grain+.023+.047*grazing;
    if(kind==7){
        vec2 st=(vec2(fract(UV.x),UV.y)*1024.-vec2(649.,9.))/366.;
        vec2 border=min(st,1.-st);
        vec2 seam=vec2(bell((border.x-.045)*235.),bell((border.y-.05)*235.));
        float height=p.z>1.1?1018.:229.;
        c+=vec3(.46,.313,.19)*dot(seam,smoothstep(vec2(-.5),vec2(.12),sin(st.yx*vec2(height,139.))));
        if(p.z<1.1){
            // Die-stamped horseshoe on both faces of the console.
            vec2 d=(st-vec2(.5,.46))*vec2(.333,.443);
            float arc=length(vec2(d.x,max(d.y,0.)));
            float stamp=(1.-smoothstep(.008,.010,abs(arc-.071)))*(1.-smoothstep(.063,.065,-d.y));
            float stud=length(vec2(abs(d.x)-.071,abs(d.y)-.03));
            c=mix(c,vec3(.73,.49,.24)*grain,stamp*smoothstep(.003,.005,stud));
        }
    }
    ALBEDO=c;
}
