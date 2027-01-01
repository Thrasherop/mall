extends Node3D
const Parts=preload("parts.gd")
const MOMENTS=48
var ride
var travel:=0.0
var gap:float
var poses:Array[PackedFloat32Array]=[]
var finish:ShaderMaterial
var steps:MultiMesh
var stations:={}
static var saved:={}

static func install(controller:Node3D) -> void:
    var skin=new()
    controller.add_child(skin)
    skin.build(controller)

func build(controller:Node3D) -> void:
    Parts.init()
    ride=controller
    var key:String=JSON.stringify([ride.o.path,ride.o.rise,ride.o.flat,ride.o.half,ride.o.step_half,ride.o.rail_high,ride.o.rail_at,ride.o.newel,ride.o.under])
    var count:=int(ride.length/ride.PITCH)
    gap=ride.length/count
    if not saved.has(key):
        var body:=shell(false)
        var distant:=shell(true)
        bake_steps(count)
        saved[key]=[body,poses,distant]
    poses=saved[key][1]
    finish=Parts.solid.duplicate()
    finish.set_shader_parameter("reverse_lane",not ride.o.up)
    for far_ in [false,true]:
        var skin=MeshInstance3D.new()
        skin.mesh=saved[key][2 if far_ else 0]
        skin.set_surface_override_material(0,finish)
        if far_: skin.visibility_range_begin=20.
        else: skin.visibility_range_end=20.
        add_child(skin)
    steps=MultiMesh.new()
    steps.transform_format=MultiMesh.TRANSFORM_3D
    steps.use_colors=true
    steps.use_custom_data=true
    steps.mesh=Parts.library["Tread"]
    steps.instance_count=count
    steps.buffer=poses[0]
    var node=MultiMeshInstance3D.new()
    node.multimesh=steps
    node.material_override=Parts.step
    add_child(node)

# Shared rigid frame per cross-section. Curved and straight both use the controller's centreline.
func station(s:float) -> Array:
    var key:=roundi(s*100000.0)
    if not stations.has(key):
        var a:Array=ride.along(s)
        var c:Vector2=a[0]
        var turn:=Basis(Vector3.UP,a[1])
        var slope:float=ride.steep(s)
        stations[key]=[Vector3(c.x,ride.high(s),c.y),turn,slope,float(a[2])]
    return stations[key]

func shell(far_:bool) -> ArrayMesh:
    var out:=ArrayMesh.new()
    var bays:=maxi(1,roundi(ride.length/1.2))
    var span:float=ride.length/bays
    var opt:Dictionary=ride.o
    var w:float=opt.step_half
    for surface in 2:
        var xyz:=PackedVector3Array()
        var ns:=PackedVector3Array()
        var uv:=PackedVector2Array()
        var tags:=PackedVector2Array()
        var colors:=PackedColorArray()
        var ix:=PackedInt32Array()
        var bay:Array=Parts.library["BayFar" if far_ else "Bay"].surface_get_arrays(surface)
        var end:Array=Parts.library["LandingFar" if far_ else "Landing"].surface_get_arrays(surface)
        for i in range(-1,bays+1):
            var low:=i<0
            var high:=i==bays
            var landing:=low or high
            var dir:float=-1 if high else 1
            var data:=end if landing else bay
            var start:=xyz.size()
            for j in data[Mesh.ARRAY_VERTEX].size():
                var p:Vector3=data[Mesh.ARRAY_VERTEX][j]
                var n:Vector3=data[Mesh.ARRAY_NORMAL][j]
                var tex:Vector2=data[Mesh.ARRAY_TEX_UV][j]
                var tag:Vector2=data[Mesh.ARRAY_TEX_UV2][j]
                var color:Color=data[Mesh.ARRAY_COLOR][j]
                var x:=absf(p.x)
                if x<=.59: x*=w/.59
                elif x<=.67: x=lerpf(w,opt.rail_at,(x-.59)/.08)
                else: x=lerpf(opt.rail_at,opt.half,(x-.67)/.16)
                x*=signf(p.x)*dir
                var s:float=span*(i-p.z/1.2)
                if landing:
                    s=(ride.length if high else 0.)-dir*p.z*(float(opt.newel)/.49 if p.z>0.0 else 1.)
                var frame:=station(s)
                var y:=p.y*(float(opt.under)/.61 if p.y<0 else float(opt.rail_high)/1.07)
                var turn:Basis=frame[1]
                xyz.push_back(frame[0]+turn*Vector3(x,y,0))
                var scale:=maxf(.1,1.+x*float(frame[3]))
                ns.push_back(turn*Vector3(dir*n.x,n.y,(dir*n.z+float(frame[2])*n.y)/scale).normalized())
                if surface==0 and tex.y>.875:
                    tex.x=(ride.length if high else 0.)+tex.x*dir if landing else s
                if tag.y>1.5 and high: color.r=0
                uv.push_back(tex)
                tags.push_back(tag)
                colors.push_back(color)
            for idx in data[Mesh.ARRAY_INDEX]: ix.push_back(idx+start)
        var arr:=[]
        arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX]=xyz
        arr[Mesh.ARRAY_NORMAL]=ns
        arr[Mesh.ARRAY_TEX_UV]=uv
        arr[Mesh.ARRAY_TEX_UV2]=tags
        arr[Mesh.ARRAY_COLOR]=colors
        arr[Mesh.ARRAY_INDEX]=ix
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
        out.surface_set_material(surface,Parts.solid if surface==0 else Parts.glass)
    stations.clear()
    return out

func bake_steps(count:int) -> void:
    # The transform joins centre points; custom data contains the two actual width vectors in this frame.
    for j in MOMENTS:
        var buf:=PackedFloat32Array()
        var a:Array=ride.along(gap*(float(j)/MOMENTS-.5))
        for i in count:
            var s:=gap*(i+float(j)/MOMENTS)
            var b:Array=ride.along(s+gap*.5)
            var z:Vector2=(a[0]-b[0])/.4
            var x:=Vector2(z.y,-z.x).normalized()
            var pos:Vector2=(a[0]+b[0])*.5
            var h:float=ride.high(s)+.006
            buf.append_array([x.x,0,z.x,pos.x, 0,1,0,h, x.y,0,z.y,pos.y])
            buf.append_array([1.,1.,1.,1.])
            for angle:float in [b[1],a[1]]:
                var right:=Vector2(cos(angle),-sin(angle))*((float(ride.o.step_half)-.002)/.59)
                buf.push_back(x.dot(right))
                buf.push_back(z.dot(right)/z.length_squared())
            a=b
        poses.append(buf)

func _process(dt:float) -> void:
    travel+=ride.pace*dt*(1. if ride.o.up else -1.)
    var cam=get_viewport().get_camera_3d()
    if cam and cam.global_position.distance_squared_to(ride._middle)>2500.: return
    steps.buffer=poses[int(fposmod(travel,gap)/gap*MOMENTS)%MOMENTS]
    finish.set_shader_parameter("scroll",fposmod(travel,1.))
