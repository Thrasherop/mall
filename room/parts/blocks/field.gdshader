shader_type spatial;
render_mode unshaded;
uniform sampler2D atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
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
        light*=texture(shop_light,vec2(.5+p.x/15.4,(p.z+18.)/19.7)).rgb*1.30;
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
