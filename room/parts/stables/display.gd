extends RefCounted
# Display-room adapter. Bind after parenting the room. Keep solids and actions in the host.
var room: Node3D
var root: String=get_script().resource_path.get_base_dir()+"/"
var atlas: Texture2D
var materials: Dictionary={}
var meshes: Dictionary={}
var anchors: Dictionary={}
var groups: Dictionary={}
var contact: PlaneMesh
var advance: Array
var words:=SurfaceTool.new()
var has_words:=false
var printed: MeshInstance3D
var hour:=12.:
    set(v):
        hour=fposmod(v,24.)
        for id in ["display","glass"]:
            if materials.has(id):
                var h:=cos((hour-12.)*PI/12.)
                materials[id].set_shader_parameter("daylight",smoothstep(-.17,.47,h))
                materials[id].set_shader_parameter("twilight",(1.-smoothstep(.05,.58,h))*smoothstep(-.19,.005,h))

func mat(id:String) -> ShaderMaterial:
    if materials.has(id):return materials[id]
    var m:=ShaderMaterial.new()
    m.shader=load(root+"materials/"+id+".gdshader")
    if id in ["display","letters"]:m.set_shader_parameter("atlas",atlas)
    if id in ["display","glass"]:m.set_shader_parameter("local_from_world",room.global_transform.affine_inverse())
    materials[id]=m
    hour=hour
    return m

func bind(parent: Node3D) -> void:
    room=parent
    var path:=root+"materials/display.png"
    if not "draft" in OS.get_cmdline_user_args() and ResourceLoader.exists(path) and (OS.has_feature("template") or FileAccess.file_exists(path+".import")):
        atlas=load(path)
    else:
        var image:=Image.load_from_file(ProjectSettings.globalize_path(path))
        image.generate_mipmaps()
        atlas=ImageTexture.create_from_image(image)
    contact=PlaneMesh.new()
    contact.size=Vector2.ONE
    contact.material=mat("contact")
    # Production can use the original host labels without the sample type data.

func source(id: String) -> Node3D:
    var path:=root+id+".glb"
    if not "draft" in OS.get_cmdline_user_args() and ResourceLoader.exists(path) and (OS.has_feature("template") or FileAccess.file_exists(path+".import")):
        return load(path).instantiate()
    var doc:=GLTFDocument.new()
    var state:=GLTFState.new()
    state.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
    var status:=doc.append_from_file(ProjectSettings.globalize_path(path),state,0,ProjectSettings.globalize_path(root))
    assert(status==OK)
    return doc.generate_scene(state)

func mesh(id: String) -> Mesh:
    if meshes.has(id):return meshes[id]
    if id=="contact":return contact
    var scene:=source("front_stable" if id=="surround" else id)
    var list:=scene.find_children("*","Node3D",true,false)
    if scene is MeshInstance3D:list.append(scene)
    anchors[id]={}
    for node: Node3D in list:
        if not node is MeshInstance3D:
            if node.name in ["face","plate","plate_back"]:anchors[id][String(node.name)]=node.transform
            continue
        var key:=String(node.name)
        assert(node.transform.is_equal_approx(Transform3D.IDENTITY),key)
        var geo: Mesh=node.mesh.duplicate()
        for i in geo.get_surface_count():
            var part:=geo.surface_get_material(i).resource_name
            geo.surface_set_material(i,mat("beam" if key=="beam" else "glass" if part=="glass" else "display"))
        meshes[key]=geo
    scene.free()
    assert(meshes.has(id),id)
    return meshes[id]

# Optional per-piece node for the host's _put + _on path, with unchanged hook names.
func piece(id:String) -> MeshInstance3D:
    var node:=MeshInstance3D.new()
    node.mesh=mesh(id)
    node.name=id
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for key in anchors.get(id,{}):
        var n:=Node3D.new()
        n.name=key
        n.transform=anchors[id][key]
        node.add_child(n)
    if id=="front_stable":node.add_child(piece("surround"))
    return node

func add(id:String,pose:Transform3D,code:=0.) -> int:
    if not groups.has(id):groups[id]=[]
    groups[id].append([pose,code])
    return groups[id].size()-1

func shadow(pose:Transform3D,w:float,d:float,pad:=false) -> void:
    add("contact",pose*Transform3D(Basis.from_scale(Vector3(w,1,d)),Vector3(0,.002,0)),1. if pad else 0.)

static func state(how:String) -> float:
    return 1. if how=="approved" else .5 if how=="review" else 0.

func stand(pose:Transform3D,how:String,card:=false) -> int:
    if card:
        add("holder",pose)
        shadow(pose.translated_local(Vector3(.6,0,.2)),.34,.34)
    shadow(pose,1.29,1.10)
    return add("pedestal",pose,state(how))

# Refresh display colour in place. Update the host's corresponding text at the same time.
func set_review(index:int,how:String) -> void:
    var stands:MultiMesh=room.get_node("pedestal").multimesh
    stands.set_instance_custom_data(index,Color(state(how),0,0,1))

func build() -> void:
    for id in groups:
        var arr: Array=groups[id]
        var instances:=MultiMesh.new()
        instances.transform_format=MultiMesh.TRANSFORM_3D
        instances.use_custom_data=true
        instances.use_colors=true
        instances.mesh=mesh(id)
        instances.instance_count=arr.size()
        for i in arr.size():
            instances.set_instance_transform(i,arr[i][0])
            instances.set_instance_color(i,Color.WHITE)
            instances.set_instance_custom_data(i,Color(arr[i][1],0,0,1))
        var n:=MultiMeshInstance3D.new()
        n.name=id
        n.multimesh=instances
        n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        room.add_child(n)
        print(id," x ",arr.size()," in ",instances.mesh.get_surface_count()," surfaces")
    groups.clear()
    flush_words()

# Lightweight ASCII preview labels. Keep host Label3D for full character coverage.
func label(pose:Transform3D,title:String,w:float,h:float,c:Color,limit:=22.) -> void:
    if title.is_empty():return
    if advance.is_empty():
        advance=JSON.parse_string(FileAccess.get_file_as_string(root+"advances.json"))
        words.begin(Mesh.PRIMITIVE_TRIANGLES)
        words.set_material(mat("letters"))
    var letters=[]
    var width:=0.
    for j in title.length():
        var k:=title.unicode_at(j)-32
        if k<0 or k>94:k=31
        width+=advance[k]
        letters.append(k)
    var sc:=minf(h/49.,w/maxf(width,1.))
    var x:float=-width*.5
    c.a=limit/32.
    for k in letters:
        var a:float=advance[k]
        if k>0:
            for u in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
                words.set_color(c)
                words.set_uv((Vector2(k%16,10+floori(float(k)/16.))+Vector2(.02,.02)+u*.96)/16.)
                words.add_vertex(pose*(Vector3(x+a*.5+61.44*(u.x-.5),61.44*(.5-u.y)-2.,0)*sc))
                has_words=true
        x+=a

func plate(pose:Transform3D,title:String,how:String,round_number:int) -> void:
    var done:=not how.is_empty()
    for side in [0.,PI]:
        var f:=pose*Transform3D(Basis(Vector3.UP,side),Vector3.ZERO)
        label(f.translated_local(Vector3(0,.742 if done else .72,.303)),title,.56,.078 if done else .088,Color("ffe2a8" if done else "cdbf9f"),11.)
        if done:
            var gold:=how=="approved"
            label(f.translated_local(Vector3(0,.677,.303)),"Round %d, %s"%[round_number,"signed off" if gold else "in review"],.50,.036,Color("fff3cf" if gold else "bcd9ff"),7.)

func flush_words() -> void:
    if printed:printed.queue_free()
    printed=null
    if has_words:
        words.index()
        printed=MeshInstance3D.new()
        printed.mesh=words.commit()
        printed.name="SampleType"
        printed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        room.add_child(printed)
        words.clear()
        words.begin(Mesh.PRIMITIVE_TRIANGLES)
        words.set_material(mat("letters"))
        has_words=false
