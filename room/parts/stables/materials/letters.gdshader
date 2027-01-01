shader_type spatial;
render_mode unshaded,depth_draw_never;
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying float distance_to_eye;
void vertex(){distance_to_eye=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);}
void fragment(){
    float d=texture(atlas,UV).r;
    float end=COLOR.a*32.;
    float fade=1.-smoothstep(end-.94,end,distance_to_eye);
    ALBEDO=COLOR.rgb;
    ALPHA=smoothstep(.12,.74,d)*fade;
}
