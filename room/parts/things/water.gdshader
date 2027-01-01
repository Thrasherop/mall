shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float daylight : hint_range(0.,1.) = 1.;
uniform float offset = 0.;
varying vec3 local;
void vertex(){ local=VERTEX; }
void fragment(){
    float t = mod(TIME + offset, 360.);
    vec3 sky=mix(vec3(.74,.68,.51),vec3(.83,.94,1.),daylight);
    vec3 tone=vec3(.06,.46,.44);
    float glint;
    float alpha;
    if(UV.y<0.){
        vec2 p=local.xz;
        float r=length(p);
        float ring=-UV.y;
        float d=r-(ring>1.?1.148:(ring>.6?.687:.127));
        float s=sin(r*36.-t*3.2 + .47*sin(10.*p.x+5.*p.y+t));
        float l=sin(13.*p.x+9.*p.y+.6*t)+.6*sin(27.*p.y-7.*p.x-t);
        vec3 n=normalize(vec3(s*.02+.04*l,1.,.025*l+.022*sin(17.*r-t*2.)));
        vec3 v=(INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz;
        vec3 ray=reflect(-v,n);
        float grids=abs(fract(dot(ray.xz,vec2(2.6,1.3))/max(ray.y,.29))-.5);
        float fres=pow(1.-clamp(dot(n,v),0.,1.),3.);
        float ripples=(.5+.5*s)*exp(-abs(d)*6.);
        float foam=(ring>.6 ? .54+.46*cos(atan(p.x,p.y)*(ring>1.?12.:8.)-3.14159):.25)*(1.-smoothstep(.001,.116,abs(d+.022*l)));
        glint=clamp(.09+.44*fres+.18*ripples+.21*smoothstep(.387,.5,grids)+.49*foam,0.,1.);
        alpha=.37+.49*glint;
    }else{
        float edge=abs(UV.x*2.-1.);
        float bands=.5+.5*sin(37.*UV.x+1.4*sin(12.*UV.y-6.*t+5.*UV.x));
        glint=.32+.21*bands+.22*smoothstep(.81,1.,edge)+.21*pow(UV.y,5.);
        alpha=.33+.27*glint+.16*edge;
    }
    ALBEDO=mix(tone,sky,glint)*mix(.66,1.,daylight);
    ALPHA=alpha;
}
