extends RefCounted
# Instantiate once per hall. Leave movable mesh nodes intact for the host.
const MODELS={
    "cart":preload("cart.glb"), "soda":preload("soda.glb"),
    "fountain":preload("fountain.glb"), "prizes":preload("prizes.glb"),
    "hoops_ball":preload("hoops_ball.glb")
}
const WATER=preload("water.gdshader")
const MAPS={
    "printwork":preload("materials/printwork.png"),
    "treats":preload("materials/treats.png"),
    "leather":preload("materials/leather.png"),
    "mosaic":preload("materials/mosaic.png")
}
var mats:Dictionary
var parts:={}
var rests:={}
var fixtures:={}
var options:={}
var locations:Array
var surfaces:=0

func mount(root:Node3D, finishes:Dictionary):
    mats=finishes.duplicate()
    var water:=ShaderMaterial.new()
    water.shader=WATER
    mats.water=water
    var enamel:=ShaderMaterial.new()
    enamel.shader=preload("enamel.gdshader")
    enamel.set_shader_parameter("finish",preload("materials/plaster.png"))
    mats.plaster=enamel
    mats.lining=enamel.duplicate()
    mats.lining.set_shader_parameter("stand",true)
    var printwork:=ShaderMaterial.new()
    printwork.shader=preload("print.gdshader")
    printwork.set_shader_parameter("artwork",MAPS.printwork)
    mats.printwork=printwork
    for key in MAPS:
        if key=="printwork":continue
        var m:=StandardMaterial3D.new()
        m.albedo_texture=MAPS[key]
        m.roughness=.66
        m.vertex_color_use_as_albedo=true
        m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        if key=="treats":
            m.emission_enabled=true
            m.emission_texture=MAPS[key]
            m.emission=Color("fff0cd")
            m.emission_energy_multiplier=.01
        mats[key]=m
    locations=JSON.parse_string(FileAccess.get_file_as_string("res://parts/things/placements.json"))
    for id in MODELS:
        var obj:Node3D=MODELS[id].instantiate()
        var nodes=obj.find_children("*","MeshInstance3D",true,false)
        if obj is MeshInstance3D:nodes.append(obj)
        for piece:MeshInstance3D in nodes:
            var label:=String(piece.name)
            rests[label]=piece.transform
            parts[label]=piece
            if label!=id:piece.set_meta("moves",true)
            for i in piece.mesh.get_surface_count():
                var key:=piece.mesh.surface_get_material(i).resource_name
                assert(mats.has(key),key)
                piece.set_surface_override_material(i,mats.lining if key=="plaster" and label=="cart" else mats[key])
                surfaces+=1
            if label in ["case_lid","flap","water"]:piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            if label.begins_with("prize_") or label in ["can","pretzel_1","ball"]:
                options[label]=[piece.mesh,piece.get_surface_override_material(0)]
        root.add_child(obj)
        fixtures[id]=obj
        if id in ["prizes","hoops_ball"]:obj.hide()
    for row in locations:
        var f:Node3D=fixtures[row.model]
        f.position=vec(row.at)
        f.rotation_degrees.y=row.yaw
    var contacts:=[]
    for row in locations:
        var transform:Transform3D=fixtures[row.model].transform
        if row.model=="fountain":
            contacts.append([transform,2.52,2.52,0.,.72])
        else:
            contacts.append([transform,row.solid[0]*.67,row.solid[2]*.76,1.,.49])
    root.add_child(shade(contacts))
    print("Things ",parts.size()," parts ",surfaces," surfaces ",options.keys())

static func shade(rows:Array)->MeshInstance3D:
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for row in rows:
        var t:Transform3D=row[0]
        for p in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
            st.set_color(Color(row[3],row[4],0.,1.))
            st.set_uv(p)
            st.add_vertex(t*Vector3((p.x*2.-1.)*row[1],.003,(p.y*2.-1.)*row[2]))
    var item:=MeshInstance3D.new()
    item.mesh=st.commit()
    var material:=ShaderMaterial.new()
    material.shader=preload("contact.gdshader")
    item.material_override=material
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return item

static func vec(a:Array)->Vector3:
    return Vector3(a[0],a[1],a[2])

func sunlight(day:float):
    mats.water.set_shader_parameter("daylight",day)
    mats.plaster.set_shader_parameter("daylight",day)
    mats.lining.set_shader_parameter("daylight",day)
    mats.printwork.set_shader_parameter("daylight",day)
    mats.treats.emission_energy_multiplier=.012+.125*(1.-day)

# Call after taking, returning or restocking to update the shadows in the case.
func sync_trays():
    var amount:=[Vector3.ZERO,Vector3.ZERO]
    for j in 6:
        var key:="pretzel_%d"%(j+1)
        var item:MeshInstance3D=parts[key]
        if item.visible and item.get_parent()==fixtures.cart and item.position.distance_to(rests[key].origin)<.036:
            amount[j/3][j%3]=1.
    mats.lining.set_shader_parameter("front_row",amount[0])
    mats.lining.set_shader_parameter("back_row",amount[1])

# Open first. Feed the points in reverse for a return, then restore rests[label].
func passage(label:String)->Array[Vector3]:
    var start:Vector3=rests[label].origin
    var rise:=start+Vector3.UP*(.009 if label=="can" else .066)
    return [rise,Vector3(rise.x,rise.y,.69)]

func lid(fraction:float):
    parts.case_lid.rotation_degrees.x=-34.*fraction

func vend(fraction:float,press:float):
    parts.push.position=rests.push.origin-Vector3.BACK*.007*press
    parts.flap.rotation_degrees.x=-69.*fraction

func loose(label:String)->MeshInstance3D:
    var obj:=MeshInstance3D.new()
    obj.name=label
    obj.mesh=options[label][0]
    obj.set_surface_override_material(0,options[label][1])
    obj.set_meta("moves",true)
    return obj

# Install with host.makers.merge(kit.makers(),true) once in the long-lived hall.
func makers()->Dictionary:
    return {
        "pretzel":func(v:int):return loose("pretzel_1") if v==1 else null,
        "can":func(v:int):return loose("can") if v==1 else null,
        "prize":func(v:int):return loose("prize_%d"%v) if v>=1 and v<=6 else null,
    }

static func ground(mesh:Mesh)->Vector3:
    var box:=mesh.get_aabb()
    var center:=box.get_center()
    return Vector3(-center.x,.004-box.position.y,-center.z)

# For an inert population only. Keep target IDs and floor state in the host.
func batch(label:String,positions:Array[Transform3D])->MultiMeshInstance3D:
    var holder:=MultiMeshInstance3D.new()
    var mesh:Mesh=options[label][0]
    var mm:=MultiMesh.new()
    mm.mesh=mesh
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.instance_count=positions.size()
    var offset:=ground(mesh)
    for j in positions.size():mm.set_instance_transform(j,positions[j].translated_local(offset))
    holder.multimesh=mm
    holder.material_override=options[label][1]
    return holder
