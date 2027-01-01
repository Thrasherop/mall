extends RefCounted
## One instance per hall cycle. Both files are relative so the folder can move.
const Dome = preload("firmament.gdshader")
const Weather = preload("weather.png")

static func bind(mat: ShaderMaterial) -> void:
    mat.shader = Dome
    mat.set_shader_parameter("weather",Weather)

static func directions(hour: float) -> Array[Vector3]:
    var phase := (fposmod(hour,24.0)-12.0)*PI/12.0
    # Same orientation as the hall, extended through sunset instead of parking the sun.
    var yaw := deg_to_rad(-34.0)-phase
    var lunar := phase-PI-.32
    var solar_dir := Basis.from_euler(Vector3(-deg_to_rad(64.0)*cos(phase),yaw,0)).z
    var lunar_dir := Basis.from_euler(Vector3(-deg_to_rad(58.0)*cos(lunar),yaw+PI+.32,0)).z
    return [solar_dir,lunar_dir]

static func set_hour(mat: ShaderMaterial, hour: float) -> void:
    var pair := directions(hour)
    mat.set_shader_parameter("toward_sun",pair[0])
    mat.set_shader_parameter("toward_moon",pair[1])
    mat.set_shader_parameter("morning",smoothstep(-.42,.42,-sin((hour-12.)*PI/12.)))
    mat.set_shader_parameter("drift",Vector2(sin(hour*PI/12.),cos(hour*PI/12.))*.083)
