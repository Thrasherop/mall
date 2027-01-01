shader_type sky;
uniform vec3 zenith;
uniform vec3 horizon;
uniform vec3 toward_sun;
uniform float night;
uniform float twilight;

float random_star(vec2 cell){
    vec3 p=fract(cell.xyx*vec3(.1031,.1030,.0973));
    p+=dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
void sky(){
    vec3 ray=normalize(EYEDIR);
    float elevation=clamp(ray.y,0.,1.);
    vec3 c=mix(horizon,zenith,pow(elevation,.65));
    float dot_s=max(0.,dot(ray,toward_sun));
    c+=vec3(1.,.51,.2)*twilight*pow(dot_s,6.)*.64;
    c+=vec3(1.,.89,.65)*pow(dot_s,160.)*.32*(1.-night);
    if(night>.001 && elevation>.025){
        vec2 p=ray.xz/(1.+elevation)*118.;
        vec2 id=floor(p);
        float s=random_star(id);
        vec2 delta=fract(p)-.16-.68*vec2(random_star(id+7.),random_star(id-11.));
        float radius=.055+.107*pow(s,19.);
        float spark=1.-smoothstep(.004,radius,length(delta));
        c+=vec3(1.15,1.22,1.36)*night*step(.929,s)*spark*smoothstep(.03,.17,elevation);
    }
    COLOR=c;
}
