shader_type spatial;
render_mode unshaded;
// Geometry stays in the original room. Use its inverse global transform.
uniform mat4 local_from_world;
uniform sampler2D grain : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform int kind=0;
uniform float daylight=1.;
uniform float twilight=0.;
varying vec3 pos;
void vertex(){pos=(local_from_world*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float seed(vec2 v){return fract(43.72*fract(dot(v,vec2(.219,.752))));}
void fragment(){
    vec3 n=normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 r=reflect(-normalize(mat3(local_from_world)*mat3(INV_VIEW_MATRIX)*VIEW),n);
    vec2 across=abs(n.x)>.7?pos.zy:pos.xy;
    if(abs(n.y)>.7) across=pos.xz;
    vec2 uv=across.yx*vec2(.31,.81);
    vec3 stain=vec3(.302,.561,.663);
    if(kind==1||kind==2){
        if(kind==2 || pos.y<.17 || pos.y>3.05) uv=across*vec2(.39,1.31);
        stain=vec3(.589,.47,.38);
    }
    float exposure=.83+.109*n.y+.035*n.z;
    if(kind==3){
        // Keep the old shader's 0.36 × 3.6 courses per metre. Preserve local XZ after turning the shop.
        vec2 q=pos.xz*vec2(.36,3.6);
        q.x+=seed(vec2(floor(q.y),4.))*9.;
        vec2 board=floor(q);
        vec2 f=fract(q);
        vec2 px=max(fwidth(pos.xz),vec2(.0002));
        vec2 gap=min(f,1.-f)/vec2(.36,3.6);
        vec2 span=max(vec2(.007),px);
        vec2 edge=(1.-smoothstep(.5*span,span,gap))*min(.007/px,vec2(1.));
        float k=seed(board);
        uv=pos.xz*vec2(.31,.94)+k;
        stain=vec3(.72,.668,.599)*(.80+.26*k)*(1.-.46*max(edge.x,edge.y));
        exposure+=.115*pow(max(0.,r.y),4.);
    }
    vec3 oak=textureGrad(grain,uv,dFdx(across)*.7,dFdy(across)*.7).rgb;
    if(kind==0){
        float u=across.x*5.;
        float seam=min(fract(u),1.-fract(u));
        float pixel=max(fwidth(u),.0001);
        float groove=1.-smoothstep(0.,.028+pixel,seam);
        stain*=.87+.14*seed(vec2(floor(u),6.));
        stain*=1.-.32*groove*min(1.,.032/pixel);
    }
    float side=7.4-abs(pos.x);
    float z=-pos.z;
    float room=1.-smoothstep(.14,1.28,min(side,min(z+2.5,34.4-z)));
    float light=exp(-.61*(pow(abs(mod(z-10.4,4.)-2.),2.)+pow(abs(mod(pos.x+1.975,3.95)-1.975),2.)));
    float lamp=mix(.07,.215,light);
    if(z<10.4){
        float dx=min(abs(abs(pos.x)-5.4),abs(pos.x)+3.*smoothstep(2.1,8.,z));
        float dz=min(abs(z-2.1),abs(z-9.1));
        lamp=.061+.246*exp(-.47*(dx*dx+dz*dz));
    }
    if(z<10. && side<1.2) {
        // Soft spill under the two front pendant rows and contact under wall-mounted tack.
        float bay=min(abs(z-3.12),abs(z-9.012));
        float bay_light=min(abs(z-2.1),abs(z-9.1));
        lamp+=.22*exp(-.59*bay_light*bay_light-.67*pow(abs(pos.y-2.45),2.));
        float fall=exp(-18.*pow(max(bay-.62,0.),2.)-13.*pow(max(abs(pos.y-1.67)-.47,0.),2.));
        if(kind!=3)exposure*=1.-.37*fall;
        else exposure*=1.-.55*exp(-24.*dot(vec2(side-.315,z-9.681),vec2(side-.315,z-9.681)));
    }
    if(kind==3) {
        float arch_shadow=(1.-smoothstep(.17,1.1,abs(z-10.2)))*smoothstep(1.95,2.81,abs(pos.x));
        exposure*=1.-.45*max(room,arch_shadow);
    }
    else {
        exposure*=.55+.45*smoothstep(0.,.89,pos.y);
        exposure*=1.-.33*smoothstep(3.22,3.98,pos.y);
        exposure*=.81+.19*smoothstep(.0,.67,min(abs(10.2-z),min(z+2.5,34.4-z)));
    }
    if(kind>=4){
        // Native metalwork and skirting on old, UV-less wall and roof sections.
        float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
        float glint=pow(max(0.,dot(r,normalize(vec3(.49,.26,.83)))),10.);
        oak=textureGrad(grain,across*.4,dFdx(across)*.4,dFdy(across)*.4).rgb;
        stain=(kind==4 ? vec3(.32,.357,.435) : vec3(1.12,.96,.66))*(1.+edge*.28+.36*glint);
        exposure=.73+.097*n.y;
    }
    float incoming=(1.-smoothstep(.1,6.,z))*(1.-smoothstep(.7,2.4,abs(abs(pos.x)-4.)));
    ALBEDO=oak*stain*(exposure+lamp+incoming*(.34*daylight+twilight*vec3(.26,.08,.01)));
}
