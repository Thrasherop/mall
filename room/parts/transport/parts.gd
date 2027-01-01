extends RefCounted
const LANE = preload("lane.glb")
const LIFT = preload("lift.glb")
const FAR = preload("distant.glb")
const FINISH = preload("finish.gdshader")
const GLAZE = preload("glaze.gdshader")
static var library := {}
static var solid: ShaderMaterial
static var glass: ShaderMaterial
static var active: ShaderMaterial
static var step: ShaderMaterial

static func init() -> void:
    if solid: return
    solid=ShaderMaterial.new()
    solid.shader=FINISH
    solid.set_shader_parameter("atlas",preload("finishes.png"))
    active=solid.duplicate()
    active.set_shader_parameter("lit",true)
    step=solid.duplicate()
    step.set_shader_parameter("step_mesh",true)
    glass=ShaderMaterial.new()
    glass.shader=GLAZE
    for scene: PackedScene in [LANE,LIFT,FAR]:
        var root=scene.instantiate()
        for obj in root.get_children():
            if obj is MeshInstance3D and not "Copy" in obj.name:
                var mesh: Mesh=obj.mesh
                for i in mesh.get_surface_count():
                    var clear: bool=mesh.surface_get_material(i).resource_name.begins_with("Glass")
                    mesh.surface_set_material(i,glass if clear else solid)
                library[String(obj.name)]=mesh
        root.free()

static func put(parent:Node3D,key:String,p:=Vector3.ZERO,yaw:=0.0) -> MeshInstance3D:
    var node=MeshInstance3D.new()
    node.mesh=library[key]
    node.name=key
    node.position=p
    node.rotation.y=yaw
    parent.add_child(node)
    return node
