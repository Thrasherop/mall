shader_type spatial;
uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool enamel;
void vertex(){
    if(enamel) {
        UV += round(INSTANCE_CUSTOM.rg*vec2(8.,16.))/vec2(8.,16.);
    } else {
        UV += INSTANCE_CUSTOM.ba;
    }
}
void fragment(){
    ALBEDO=texture(finish,UV).rgb*COLOR.rgb;
    ROUGHNESS=enamel ? .36 : .49;
}
