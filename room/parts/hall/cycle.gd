extends Node3D
## One local solar hour. The host can supply its Utah clock without a per-frame timer.
var hour := 12.0:
    set(value):
        hour=fposmod(value,24.)
        if is_inside_tree() and sky.shader: apply()
var env := Environment.new()
var sky := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var surfaces := {}
var glints
var reflections:=preload("res://parts/hall/hall_light.gd").new()

func setup(materials: Dictionary, initial: float) -> void:
    surfaces=materials
    env.background_mode=Environment.BG_SKY
    env.sky=Sky.new()
    env.sky.radiance_size=Sky.RADIANCE_SIZE_32
    sky.shader=load("res://parts/hall/materials/sky.gdshader")
    env.sky.sky_material=sky
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    get_world_3d().environment=env
    var baseline:="before" in OS.get_cmdline_user_args()
    sun.directional_shadow_max_distance=72. if baseline else 57.
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_split_1=.35 if baseline else .112
    sun.directional_shadow_blend_splits=true
    sun.shadow_bias=.16 if baseline else .17
    sun.shadow_normal_bias=1.16 if baseline else 1.66
    sun.shadow_blur=1. if baseline else 1.35
    add_child(sun)
    fill.rotation_degrees=Vector3(-24,124,0)
    add_child(fill)
    hour=initial

func apply() -> void:
    reflections.hour=hour
    var phase := (hour-12.)*PI/12.
    var height := cos(phase)
    var day := smoothstep(-.17,.47,height)
    var sunset := (1.-smoothstep(.05,.58,height))*smoothstep(-.19,.005,height)
    var lit := smoothstep(-.10,.25,height)
    var night := 1.-smoothstep(-.24,.01,height)
    glints.visible=night>.001
    glints.material.set_shader_parameter("power",night)
    for name in ["boards","paving","ceiling","plaster","wood","type"]:
        surfaces[name].set_shader_parameter("after_hours",night)
    var backdrop: StandardMaterial3D=surfaces.backdrop
    backdrop.emission_enabled=night>.001
    backdrop.emission=Color("ffbf80")
    backdrop.emission_texture=backdrop.albedo_texture
    backdrop.emission_energy_multiplier=.31*night
    sun.rotation_degrees=Vector3(-maxf(3.,height*64.),-34.-phase*58.,0.)
    sun.light_color=Color("ff9d58").lerp(Color("fff0dc"),smoothstep(.04,.85,height))
    sun.light_energy=lit*lerpf(.35,.265,day)*smoothstep(.005,.067,height)
    sun.shadow_enabled=height>.005
    sun.visible=sun.shadow_enabled
    fill.light_color=Color("ffb773").lerp(Color("ffe5c8"),day)
    fill.light_energy=lerpf(.17,.107,day)
    env.ambient_light_color=Color("d5c5ca").lerp(Color("fff9f8"),day).lerp(Color("ffd5bb"),sunset*.64)
    env.ambient_light_energy=.31+.39*day+.06*sunset
    env.ambient_light_energy+=.042*night
    var east := hour<12.
    var high := Vector3(.029,.060,.151).lerp(Vector3(.32,.626,.87),day)
    var low := Vector3(.145,.205,.34).lerp(Vector3(.93,.965,1.),day)
    high=high.lerp(Vector3(.37,.51,.77) if east else Vector3(.25,.24,.56),sunset)
    low=low.lerp(Vector3(1.,.80,.63) if east else Vector3(1.,.47,.26),sunset)
    sky.set_shader_parameter("zenith",high)
    sky.set_shader_parameter("horizon",low)
    sky.set_shader_parameter("night",night)
    sky.set_shader_parameter("twilight",sunset)
    sky.set_shader_parameter("toward_sun",sun.basis.z)
    for key in ["boards","paving","ceiling","glass","brass","wood","plaster","stone","dark_metal"]:
        surfaces[key].set_shader_parameter("daylight",day)
        surfaces[key].set_shader_parameter("twilight",sunset)
    surfaces.lamp.albedo_color=Color("ffcf86").lerp(Color("fff0d4"),day)
    surfaces.rent.albedo_color=Color("efc995").lerp(Color.WHITE,day)
    var screen: StandardMaterial3D=surfaces.screen
    screen.emission_enabled=true
    screen.emission_texture=screen.albedo_texture
    screen.emission_operator=BaseMaterial3D.EMISSION_OP_ADD
    screen.emission=Color("ffbb7c")
    screen.emission_energy_multiplier=(1.-day)*.14+night*.22
    # The shop colours live in the vertex stream. Lift them together, with
    # compensation for the warmer ambient light. Emitting plaster loses hue.
    var ink: StandardMaterial3D=surfaces.ink
    ink.emission_energy_multiplier=0.
    ink.albedo_color=Color.WHITE.lerp(Color(1.88,2.22,2.23),.52*(1.-day)+.48*night)
