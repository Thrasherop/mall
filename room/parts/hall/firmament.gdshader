shader_type sky;
// Weather is linear numeric data, not a coloured panorama.
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
uniform vec3 toward_sun = vec3(0.0,1.0,0.0);
uniform vec3 toward_moon = vec3(0.0,-1.0,0.0);
uniform vec2 drift;
uniform float morning;

float hash21(vec2 cell){
    vec3 p=fract(cell.xyx*vec3(.1031,.1030,.0973));
    p+=dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
vec3 stars(vec3 r){
    vec2 q=r.xz/(1.+r.y)*151.;
    vec2 k=floor(q);
    float seed=hash21(k);
    vec2 d=fract(q)-.16-.68*vec2(hash21(k+7.7),hash21(k-13.12));
    float s=fract(seed*33.2);
    float rad=.084+.129*pow(s,7.);
    float glint=(1.-smoothstep(0.,rad,length(d)))*(.36+s*.89)*step(.93,seed);
    return mix(vec3(.72,.85,1.),vec3(1.,.85,.62),fract(seed*85.))*glint;
}
vec3 lunar_face(vec3 d,vec3 moon,vec3 sun){
    vec3 right=normalize(cross(vec3(0.,1.,0.),moon));
    vec3 up=cross(moon,right);
    vec2 st=vec2(dot(d,right),dot(d,up))/.032;
    float z=sqrt(max(0.,1.-dot(st,st)));
    vec3 normal=right*st.x+up*st.y-moon*z;
    float albedo=textureLod(weather,(vec2(.5)+st*.476)*.375,1.5).b;
    float light=dot(normal,sun);
    return vec3(.94,.946,1.)*(.12+smoothstep(-.085,.11,light)*(.58+.52*max(light,0.)))*albedo;
}
void sky(){
    vec3 d=normalize(EYEDIR);
    float h=clamp(d.y,0.,1.);
    vec3 sun=toward_sun;
    vec3 moon=toward_moon;
    float day=smoothstep(-.115,.27,sun.y);
    float night=1.-smoothstep(-.27,-.03,sun.y);
    float amber=smoothstep(-.21,.018,sun.y)*(1.-smoothstep(.07,.46,sun.y));
    vec2 east=normalize(sun.xz+vec2(.0001));
    float side=.5+.5*dot(normalize(d.xz+vec2(.0001)),east);
    float s=clamp(dot(d,sun),0.,1.);
    float m=clamp(dot(d,moon),0.,1.);
    float haze=exp(-3.85*h);
    vec3 top=mix(vec3(.019,.039,.111),vec3(.118,.392,.716),day);
    vec3 edge=mix(vec3(.159,.205,.325),vec3(.876,.93,.982),day);
    vec3 azure=mix(top,edge,haze);
    vec3 warm=mix(vec3(1.,.34,.106),vec3(1.,.61,.34),morning);
    vec3 peach=mix(vec3(.73,.37,.41),vec3(.984,.633,.542),side);
    vec3 dusk_top=mix(vec3(.105,.134,.36),vec3(.202,.374,.627),morning);
    vec3 dusk=mix(dusk_top,mix(peach,warm,pow(side,5.)),exp(-h*4.45));
    dusk+=mix(vec3(.193,.077,.106),vec3(.31,.135,.075),side)*exp(-abs(h-.173)*9.);
    vec3 col=mix(azure,dusk,amber*.94);
    if(night>.001 && h>.012){
        col+=stars(d)*night*smoothstep(.035,.24,h);
    }
    float lunar=smoothstep(-.03,.12,moon.y);
    float solar=smoothstep(-.055,.014,sun.y);
    float moon_dist=length(d-moon);
    float sun_dist=length(d-sun);
    col+=vec3(.36,.49,.78)*(.14*pow(m,19.)+.42*pow(m,460.))*lunar;
    col+=mix(vec3(1.,.819,.561),vec3(.99,.554,.167),amber)*solar*(.201*pow(s,6.)+.40*pow(s,118.)+.48*pow(s,1350.));
    if(moon_dist<.035){
        col=mix(col,lunar_face(d,moon,sun),lunar*(1.-smoothstep(.0306,.033,moon_dist))*(1.-.70*day));
    }
    col=mix(col,vec3(1.9,1.64,1.19),solar*(1.-smoothstep(.016,.018,sun_dist)));
    // Two projected weather levels. Offset sample represents shadow across the bank.
    vec2 uv=d.xz*(.233/(h+.096))+drift+vec2(.734,.423);
    vec2 air=texture(weather,uv).rg;
    vec2 depth=texture(weather,uv-east*.019).rg;
    vec2 high=texture(weather,uv*vec2(.33,1.36)+vec2(.33,.23)-drift*1.7).rg;
    float veil=smoothstep(.52,.92,high.g)*.25*smoothstep(.01,.19,h);
    float amount=air.r+(air.g-.48)*.119+(high.g-.48)*.065;
    float cloud=smoothstep(.045,.71,amount)*smoothstep(.009,.139,h);
    float thin=smoothstep(.01,.3,amount)*(1.-smoothstep(.31,.82,amount));
    float bright=clamp(.93-amount*.61+(air.r-depth.r)*.83+(air.g-.5)*.4,0.,1.);
    vec3 cream=mix(vec3(1.,.997,.985),mix(peach,vec3(1.,.813,.502),side),amber);
    vec3 base=mix(vec3(.546,.642,.771),vec3(.349,.255,.434),amber);
    vec3 clouds=mix(base,cream,bright);
    clouds+=.18*thin*mix(vec3(.87,.93,1.),vec3(1.,.51,.24),amber);
    clouds+=pow(s,11.)*solar*(.17+.63*thin)*vec3(1.,.815,.589);
    vec3 nocturne=mix(vec3(.06,.074,.145),vec3(.18,.225,.331),bright);
    nocturne+=vec3(.55,.62,.845)*lunar*pow(m,35.)*(.17+.42*thin);
    clouds=mix(clouds,nocturne,1.-smoothstep(-.202,.003,sun.y));
    float mist=clamp(veil+cloud*(.97-.43*night),0.,.986);
    col=mix(col,mix(clouds,edge,.28*haze),mist);
    col=mix(mix(vec3(.064,.074,.114),vec3(.401,.435,.461),day),col,smoothstep(-.16,-.002,d.y));
    COLOR=col;
}
