shader_type spatial;
render_mode unshaded;
uniform sampler2D atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool landscape=false;
uniform bool shop=false;
uniform sampler2D shop_light:filter_linear,repeat_disable;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
    vec2 tile=floor(UV*8.);
    float k=tile.x+tile.y*8.;
    vec3 c=texture(atlas,UV).rgb;
    vec3 light=COLOR.rgb;
    if(shop && p.y<.001 && k==32.){
        light*=texture(shop_light,vec2(.5+p.x/6.8,1.+p.z/18.)).rgb*1.30;
    }
    if(landscape){
        float shade=.5+.5*sin(p.x*1.43+p.z*.52+sin(p.z*1.81))*cos(p.z*1.3-p.x*.7);
        light*=mix(vec3(.87,.94,1.),vec3(1.23,1.14,1.),shade);
        if(p.z< -16.85 && p.x>1.25 && p.x<4. && p.y<2.6){
            light*=mix(vec3(1.),vec3(.36,.39,.52),smoothstep(16.85,18.,-p.z));
        }
    }
    if(k==16. || k==17.){
        vec2 st=floor((p.xz+p.yy)*30.);
        float ripple=sin(st.y*.57+TIME*1.8+sin(st.x*.18))+sin(st.x*.22-st.y*.63+TIME);
        c=mix(c,vec3(.19,.64,.71),.45);
        c+=vec3(.39,.42,.41)*smoothstep(1.59,1.78,ripple);
        light=max(light,vec3(.7,.84,.92));
    }
    vec3 rgb=c*light;
    if(k==24. || k==26.)rgb=mix(c,vec3(1.,.94,.67),.63);
    if(k==41.)rgb+=vec3(.23,.16,.091)*pow(1.-abs(dot(VIEW,NORMAL)),2.);
    ALBEDO=rgb;
}
