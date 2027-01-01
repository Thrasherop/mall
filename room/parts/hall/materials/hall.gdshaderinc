// One inset 328 x 164 panorama per cell. Columns are locations, rows are times.
// Only the active pair of times and nearest two stations need sampling.
uniform sampler2D hall_atlas : source_color, filter_linear, repeat_disable;
uniform bool hall_ready=false;
uniform float hall_phase=0.;
uniform vec3 hall_size=vec3(19.,12.,28.);
uniform vec3 hall_gallery=vec3(-6.,7.65,19.25);
uniform vec3 hall_entrance=vec3(0.,1.65,26.);

vec3 hall_lookup(vec3 dir,float col,float rough){
    vec3 ray=normalize(dir);
    float u=atan(ray.x,-ray.z+0.000001)*.159154943+.5;
    float v=acos(clamp(ray.y,-1.,1.))*.318309886;
    float row=floor(hall_phase);
    vec2 uv=(vec2(col*336.+4.,row*168.+rough*504.+2.)+vec2(u*328.,v*164.))/1008.;
    vec3 a=texture(hall_atlas,uv).rgb;
    float k=hall_phase-row;
    if(k>0.)a=mix(a,texture(hall_atlas,uv+vec2(0.,.166666667)).rgb,k);
    return a;
}

// Project the reflected ray to the shop line or deck, then back to the camera.
// Works for both sides of glass. The mall origin and axes are the layout's.
vec3 hall_reflection(vec3 p,vec3 r,bool soft){
    vec2 q=p.xz/hall_size.xz;
    vec2 d=r.xz/hall_size.xz;
    float a=max(dot(d,d),.000001),b=dot(d,q);
    float wall=(sqrt(max(0.,b*b-a*(dot(q,q)-1.)))-b)/a;
    float t=(r.y>0. ? hall_size.y+1.5-p.y : p.y)/max(abs(r.y),.001);
    vec3 hit=p+clamp(min(wall,t),1.25,56.)*r;
    // For surfaces outside the oval, fade smoothly back to directional sampling.
    float correction=.69*(1.-smoothstep(1.11,1.62,length(q)));
    float upper=smoothstep(hall_gallery.y-3.95,hall_gallery.y-1.,p.y);
    float w=upper*(1.-smoothstep(11.,36.,distance(p.xz,hall_gallery.xz)));
    float e=(1.-smoothstep(2.,4.,p.y))*(1.-smoothstep(4.,15.,distance(p.xz,hall_entrance.xz)));
    vec3 station=e>w ? hall_entrance : hall_gallery;
    float weight=max(w,e);
    float band=soft ? 1. : 0.;
    vec3 base=vec3(0.);
    if(weight<1.){
        vec3 delta=hit-vec3(0.,2.15,0.);
        float shift=correction*smoothstep(0.,13.,dot(delta,r));
        base=hall_lookup(mix(18.*r,delta,shift),0.,band);
    }
    if(weight>.001){
        vec3 delta=hit-station;
        float shift=correction*.76*smoothstep(0.,9.,dot(delta,r));
        vec3 local=hall_lookup(mix(12.*r,delta,shift),e>w?2.:1.,band);
        base=mix(base,local,weight);
    }
    return base;
}
