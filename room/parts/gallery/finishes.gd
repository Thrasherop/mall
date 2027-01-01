extends RefCounted
# One set per tenant. Set tile and old_room to the corresponding world transforms.
var tile := Transform3D.IDENTITY
var old_room := Transform3D.IDENTITY
var stable := false
var shared := {}
var base_path: String = get_script().resource_path.get_base_dir().path_join("materials") + "/"
var textures := {}
var hour := 12.:
    set(value):
        hour=fposmod(value,24.)
        for mat in shared.values():update_time(mat)

func update_time(mat: Material) -> void:
    if not mat is ShaderMaterial:return
    var height := cos((hour-12.)*PI/12.)
    mat.set_shader_parameter("daylight",smoothstep(-.17,.47,height))
    mat.set_shader_parameter("twilight",(1.-smoothstep(.05,.58,height))*smoothstep(-.19,.005,height))

func texture(id: String) -> Texture2D:
    if textures.has(id):return textures[id]
    var path := base_path+id+".png"
    if ResourceLoader.exists(path) and (OS.has_feature("template") or FileAccess.file_exists(path+".import")):
        textures[id]=load(path)
    else:
        var img := Image.load_from_file(ProjectSettings.globalize_path(path))
        img.generate_mipmaps()
        textures[id]=ImageTexture.create_from_image(img)
    return textures[id]

func get_finish(id: String) -> Material:
    if shared.has(id):return shared[id]
    var m := ShaderMaterial.new()
    var src := "plaster" if id in ["lamp","brass","ink","ceiling"] else id
    if id=="apron":src="boards"
    m.shader=load(base_path+("pane" if id=="glass" else "finish")+".gdshader")
    m.set_shader_parameter("surface",texture(src))
    m.set_shader_parameter("local_from_world",tile.affine_inverse())
    if id!="glass":
        m.set_shader_parameter("grain",texture("wood"))
        m.set_shader_parameter("vestibule",stable)
        m.set_shader_parameter("kind",{"boards":1,"brass":2,"typeface":3,"lamp":4,"linen":5,"ceiling":6,"ink":7}.get(id,0))
        if id=="apron":m.set_shader_parameter("kind",8)
        if id=="guide":m.set_shader_parameter("kind",3)
    update_time(m)
    shared[id]=m
    return m

# 0 painted boards, 1 walnut posts and rails, 2 trusses, 3 existing floor planes.
func grain(kind: int) -> ShaderMaterial:
    if shared.has(kind):return shared[kind]
    var m := ShaderMaterial.new()
    m.shader=load(base_path+"stable.gdshader")
    m.set_shader_parameter("local_from_world",old_room.affine_inverse())
    m.set_shader_parameter("kind",kind)
    m.set_shader_parameter("grain",texture("wood"))
    update_time(m)
    shared[kind]=m
    return m

# Apply to wall_stable or truss before Build.piece replaces the named materials.
func coat(mesh: MeshInstance3D,beam: bool) -> void:
    for i in mesh.mesh.get_surface_count():
        var id := mesh.mesh.surface_get_material(i).resource_name
        if id=="main":mesh.set_surface_override_material(i,grain(0))
        if id=="walnut":mesh.set_surface_override_material(i,grain(2 if beam else 1))
        if id in ["dark","metal"]:mesh.set_surface_override_material(i,grain(4))
        if id=="brass":mesh.set_surface_override_material(i,grain(5))
