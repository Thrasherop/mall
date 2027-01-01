shader_type spatial;
uniform sampler2D finish : source_color, filter_linear_mipmap, repeat_enable;
void fragment(){
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 r=reflect(-normalize(mat3(INV_VIEW_MATRIX)*VIEW),n);
    float line=smoothstep(.42,.56,r.y)-smoothstep(.56,.68,r.y);
    float gleam=smoothstep(.85,.998,dot(r,normalize(vec3(.6,.31,.71))))+.77*smoothstep(.91,.997,dot(r,normalize(vec3(-.35,-.1,.75))));
    float fr=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    float stripe=.26*line+.48*gleam+.31*fr;
    vec3 metal=texture(finish,UV).rgb*pow(max(COLOR.rgb,vec3(.001)),vec3(.59));
    ALBEDO=metal*.84;
    EMISSION=metal*(.15+stripe)+vec3(.14,.11,.08)*stripe;
    ROUGHNESS=.29;
    METALLIC=.18;
}
