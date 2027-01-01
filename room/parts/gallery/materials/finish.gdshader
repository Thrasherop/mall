shader_type spatial;
render_mode unshaded;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float daylight=1.;
uniform float twilight=0.;
uniform int kind=0;
uniform bool vestibule=false;
uniform mat4 local_from_world;
varying vec3 pos;
void vertex(){pos=(local_from_world*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec3 n=normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 r=reflect(-normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*VIEW),n);
    vec3 paint=texture(surface,UV).rgb;
    // The bake is linear vertex data. Compatibility evaluates unshaded colour in display space.
    vec3 shade=OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(.0001)),vec3(.59)) : COLOR.rgb;
    float spill=smoothstep(-7.,.3,pos.z);
    float opening=clamp(spill+(1.-spill)*smoothstep(.1,1.4,pos.z),0.,1.);
    vec3 light=mix(vec3(1.,.978,.952),vec3(.51,.434,.397)+vec3(.49,.56,.60)*daylight,opening);
    light+=twilight*opening*vec3(.15,.053,.012);
    light*=.87+.11*n.y+.048*n.x+.03*n.z;
    if(kind==1) {
        float reflection=smoothstep(.57,.93,r.y);
        paint+=.35*(texture(grain,UV*vec2(3.,5.)).g-.69);
        paint*=vec3(1.09,.992,.86);
        paint+=vec3(.08,.073,.058)*reflection;
    }
    if(kind==2){
        float glint=smoothstep(.83,1.,dot(r,normalize(vec3(.52,.31,.77))))+smoothstep(.82,.99,dot(r,normalize(vec3(-.53,.45,-.5))));
        paint+=glint*.39+pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.)*.29;
        light+=vec3(.102,.072,.02);
    }
    if(vestibule && pos.z<-.5){
        float t=abs(pos.x);
        float dist=abs(abs(t-4.)-1.479);
        float pool=exp(-1.73*(dist*dist+pow(abs(pos.y-2.),2.)+.53*pow(abs(pos.z+1.67),2.)));
        light+=vec3(.58,.401,.19)*pool;
    }
    if(vestibule && abs(pos.z+12.2)<.21 && pos.y<3.91){
        float door=abs(abs(pos.x)-3.965);
        float ao=.54+.36*smoothstep(.0,.79,pos.y);
        float rim=exp(-.78*pow(abs(door-1.16),2.)-.57*pow(abs(pos.y-2.49),2.));
        light*=ao+vec3(.28,.20,.119)*rim;
        if(abs(pos.z+12.2)<.121 && pos.y<2.94) {
            float brace=abs(abs(pos.y-1.48)-1.20*door);
            light*=.94-.47*exp(-24.*max(0.,min(brace-.078,1.03-door)));
        }
    }
    if(kind==3){light=.54*light+.55;}
    if(kind==4){paint=mix(vec3(1.,.82,.612),vec3(1.,.955,.838),mix(1.,daylight,opening));light=vec3(1.);}
    if(kind==5){light=vec3(1.,.975,.948);}
    if(kind==6){
        shade=vec3(1.,.976,.941);
        vec2 coords=abs(n.y)>.7?pos.xz:pos.xy;
        paint=texture(surface,coords*.5).rgb;
        if(n.y<-.8 && vestibule && pos.z<-2.){
            float z=-pos.z-2.;
            float x=abs(pos.x);
            float dx=min(x,abs(x-5.4));
            float dz=min(abs(z-2.1),abs(z-9.1));
            float bulb=exp(-2.05*(dx*dx+dz*dz))*(1.-step(5.,z)*(1.-step(2.7,x)));
            float lampx=max(min(x,abs(x-3.95))-.86,0.);
            float lampz=abs(mod(z-10.4,4.)-2.);
            float bar=exp(-4.92*(lampx*lampx+lampz*lampz));
            light*=.84+vec3(.541,.44,.307)*(z<10.2?bulb:bar);
        } else if(n.y<-.8) light*=.91+.32*exp(-3.*pow(length(mod(pos.xz,vec2(3.5))-1.75),2.));
    }
    if(kind==7)shade=vestibule?vec3(.46,.27,.20):vec3(.58,.31,.21);
    if(kind==8){
        shade=vec3(.92,.87,.81);
        paint=texture(surface,pos.xz/vec2(7.68,6.4)).rgb;
        if(pos.z<1.15)paint=vec3(.77,.73,.67)+.19*(paint-.7);
    }
    ALBEDO=paint*shade*light;
}
