extends RefCounted
## Share one instance per hall. Bind shared material resources once, then set hour.
const ROOT="res://parts/hall/materials/"
var atlas:Texture2D
var anchor:=Vector3(-6.,7.65,19.25)
var entry:=Vector3(0.,1.65,26.)
var size:=Vector3(19.,12.,28.)
var materials:Array[ShaderMaterial]=[]
var phase:=0.
var hour:=12.:
    set(value):
        hour=fposmod(value,24.)
        # Symmetric dawn and sunset. Exact captures at noon, 17.76 and 22.
        var distance:=absf(hour-12.)
        phase=smoothstep(3.35,5.76,distance)+smoothstep(5.76,7.25,distance)
        for m in materials:m.set_shader_parameter("hall_phase",phase)

func setup(levels:int,layout:Dictionary):
    var measures:Dictionary=layout.measures
    size=Vector3(measures.hall.half_x,measures.storey.height*levels,measures.hall.half_z)
    anchor.y=measures.storey.height+measures.eye
    entry.y=measures.eye
    var path:=ROOT+"hall_%d.png"%levels
    if ResourceLoader.exists(path) and (OS.has_feature("web") or FileAccess.file_exists(path+".import") or not OS.has_feature("editor")):
        atlas=load(path)
    else:
        atlas=ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
    for m in materials:configure(m)

func configure(m:ShaderMaterial):
    m.set_shader_parameter("hall_atlas",atlas)
    m.set_shader_parameter("hall_size",size)
    m.set_shader_parameter("hall_gallery",anchor)
    m.set_shader_parameter("hall_entrance",entry)
    m.set_shader_parameter("hall_phase",phase)
    m.set_shader_parameter("hall_ready",atlas!=null)

func bind(m:ShaderMaterial):
    if not m in materials:materials.append(m)
    configure(m)

func unbind(m:ShaderMaterial):
    materials.erase(m)
    m.set_shader_parameter("hall_ready",false)
    m.set_shader_parameter("hall_atlas",null)

func pane(family:int,texture:Texture2D=null)->ShaderMaterial:
    var m:=ShaderMaterial.new()
    m.shader=load(ROOT+"reflection.gdshader")
    m.set_shader_parameter("family",family)
    if texture:m.set_shader_parameter("finish",texture)
    m.set_shader_parameter("storey",anchor.y-entry.y)
    m.set_shader_parameter("roof",size.y)
    m.set_shader_parameter("extent",2.*Vector2(size.x+1.,size.z+1.))
    bind(m)
    return m
