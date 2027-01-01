shader_type spatial;
render_mode unshaded, cull_disabled;
varying float heat;
void vertex(){
    float f=smoothstep(.40,.95,VERTEX.y);
    float phase=VERTEX.x*17.3+VERTEX.z*14.;
    float dance=sin(TIME*5.16+phase)+.45*sin(TIME*9.67-phase*1.37);
    VERTEX.x+=f*.041*dance;
    VERTEX.y+=f*.069*sin(TIME*7.6+phase*1.34);
    heat=.94+.075*dance;
}
void fragment(){
    ALBEDO=COLOR.rgb*heat+vec3(.12,.036,.004);
}
