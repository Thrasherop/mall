shader_type spatial;
render_mode unshaded;
uniform sampler2D characters : filter_linear_mipmap_anisotropic,repeat_disable;
uniform float after_hours;
void fragment(){
    float coverage=texture(characters,UV).r;
    ALBEDO=vec3(1.,.947,.829);
    ALPHA=coverage;
    if(after_hours>0.){
        float halo=textureLod(characters,UV,3.4).r;
        // Keep fine strokes legible as the name atlas drops to smaller mips.
        float stroke=coverage*(1.+.42*after_hours*(1.-coverage));
        ALPHA=max(stroke,halo*after_hours*.64);
        ALBEDO=mix(ALBEDO,mix(vec3(1.,.76,.41),vec3(1.,.985,.86),stroke),after_hours);
    }
}
