extends RefCounted
const Parts = preload("parts.gd")
var lift
var hand: float
var switches := []
var screens := []
var wheels := []
var current:=-1
var heading:float
var panels:=[]
var doors:MultiMesh
var prior:=-1.
var last_level:=-1

func mount(owner_lift:Node3D,sign_:float) -> void:
    Parts.init()
    lift=owner_lift
    hand=sign_
    var m:Dictionary=lift.m
    var hd:float=m.half_depth
    for i in lift.floors:
        var y:float=i*lift.rise
        var side:float=lift.side(i)
        var yaw:=0.0 if i==0 else PI
        var bay=Parts.put(lift,"Base" if i==0 else ("Upper" if i==lift.floors-1 else "Middle"),Vector3.UP*y)
        bay.scale.x=hand
        Parts.put(lift,"Portal",Vector3(0,y,side*hd),yaw)
        screens.append(Parts.put(lift,"Read1",Vector3(0,y+2.42,side*(hd+.099)),yaw))
    var deck=Parts.put(lift,"Crown",Vector3.UP*lift.top)
    deck.scale.x=hand
    var line=Vector3((m.half_width-.14)*hand,0,.45)
    heading=atan2(-line.z,line.x)
    for p in [line.normalized()*.292,line-line.normalized()*.292]:
        var wheel=Parts.put(lift,"Sheave",p+Vector3.UP*(lift.top-.4),heading)
        if hand<0: wheel.scale.z=-1
        wheels.append(wheel)

func car(body:Node3D) -> void:
    Parts.put(body,"Car").scale.x=hand
    screens.append(Parts.put(body,"Read1",Vector3(-hand*(lift.m.half_width-.47),1.798,0),hand*PI/2))

func button(node:Node3D, f:int, call_station:bool) -> void:
    var face=Parts.put(node,"Call" if call_station else "Key"+str(f+1))
    switches.append([face,f])
    face.visibility_range_end=21

func leaf(node:Node3D) -> void:
    panels.append(node)

func suspend(weight:Node3D) -> void:
    Parts.put(weight,"Balance").scale.x=hand
    lift.ropes.append(Parts.put(lift,"Fall",Vector3.ZERO,heading))
    lift.ropes.append(Parts.put(lift,"Fall",Vector3(hand*(lift.m.half_width-.14),0,.45),heading))

func update() -> void:
    if not doors:
        # Keep the original physics pivots and submit all moving leaves together.
        doors=MultiMesh.new()
        doors.transform_format=MultiMesh.TRANSFORM_3D
        doors.mesh=Parts.library.Leaf
        doors.instance_count=panels.size()
        var batch=MultiMeshInstance3D.new()
        batch.multimesh=doors
        lift.add_child(batch)
    var y:float=lift.cab.position.y
    var f:=roundi(y/lift.rise)
    if current!=f:
        for panel in screens: panel.mesh=Parts.library["Read"+str(f+1)]
        current=f
    for key in switches:
        var on:bool=key[1]==lift.goal or key[1] in lift.calls or (key[1]==lift.level and lift.open>0)
        var finish=Parts.active if on else Parts.solid
        if key[0].material_override!=finish: key[0].material_override=finish
    if prior==y and last_level==lift.level: return
    prior=y
    last_level=lift.level
    var axis:=Basis(Vector3.UP,heading)*Basis(Vector3.BACK,-y/.292)
    for wheel in wheels: wheel.basis=axis*Basis.from_scale(Vector3(1,1,hand))

func slide() -> void:
    # Called after _slide, only on frames when the cab or leaves have moved.
    for i in panels.size():
        var panel:Node3D=panels[i]
        var pose:=panel.transform
        if panel.get_parent()==lift.cab: pose=lift.cab.transform*pose
        doors.set_instance_transform(i,pose)
