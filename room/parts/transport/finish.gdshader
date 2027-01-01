shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D atlas : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float scroll;
uniform bool lit;
uniform bool step_mesh;
uniform bool reverse_lane;

void vertex() {
    if (step_mesh) {
        // End sections normal to the path. Follows both joins on an arc-line-arc.
        float end = VERTEX.z / .4 + .5;
        vec2 axis = mix(INSTANCE_CUSTOM.xy, INSTANCE_CUSTOM.zw, end);
        VERTEX.xz = VERTEX.x * axis + vec2(0., VERTEX.z);
    }
}

void fragment() {
    if (!FRONT_FACING) NORMAL=-NORMAL;
    vec2 uv=UV;
    float code=UV2.y;
    bool belt=uv.y>.875;
    if (belt) uv.x-=scroll;
    vec3 base=COLOR.rgb;
    if (OUTPUT_IS_SRGB) base=pow(base,vec3(1./2.2));
    vec3 texel=texture(atlas,uv).rgb;
    ALBEDO=base*texel;
    ROUGHNESS=UV2.x;
    METALLIC=UV2.x<.37 ? .26 : .015;
    if (code>.5 && code<1.5) {
        ALBEDO*=.24;
        EMISSION=base*.94;
    }
    if (code>1.5 && code<2.5) {
        vec2 v=vec2(uv.x-.5,(uv.y*1024.-519.)/242.-.5);
        bool go=(COLOR.r>.5)!=reverse_lane;
        float shape=go ? min(max(abs(v.x)-.062,abs(v.y+.05)-.257),max(abs(v.y+abs(v.x)-.29)-.076,abs(v.x)-.273)) : max(abs(v.x)-.29,abs(v.y)-.065);
        vec3 signal=go ? vec3(.14,1.,.63) : vec3(1.,.22,.075);
        ALBEDO=vec3(.034,.052,.053);
        EMISSION=signal*(1.-smoothstep(-.006,.015,shape));
    }
    if (code>2.5) {
        ALBEDO*=lit ? .32 : .43;
        EMISSION=base*(lit ? 1.12 : .045);
    }
    if (belt) {
        float joint=abs(fract(uv.x+.5)-.5);
        float shine=smoothstep(.12,.88,1.-abs(dot(VIEW,NORMAL)));
        ALBEDO+=vec3(.08,.095,.105)*shine;
        ALBEDO+=.118*(1.-smoothstep(.004,.009,joint))*smoothstep(.915,.93,uv.y);
    }
    if (uv.y>.25 && uv.y<.5 && code<.5) {
        // Broad brushed highlights even in halls without a reflection probe.
        vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
        float h=abs(r.y+.20*r.x+.1*r.z);
        EMISSION=base*(.026+.12*smoothstep(.15,.42,h)+.08*smoothstep(.95,1.,cos(17.*h)));
    }
}
