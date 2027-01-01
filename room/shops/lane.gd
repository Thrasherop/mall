extends RefCounted
## Geometry in machine coordinates. Game logic and scorekeeping stay with Fun.
const HOOP := Vector3(0,1.95,-2.40)
const MID := Vector3(0,0,-1.20)
const SIZE := Vector3(1.2,2.45,3.31)
const RETURN_LIMIT := 4.5
const PROPS := [
    ["hoops",1,[-.93572,-17.91713],6.23,[1.2,2.45,3.31],"HOOPS"],
    ["hoops",1,[.51972,-17.96218],-6.23,[1.2,2.45,3.31],"HOOPS"]
]
static func inside(p:Vector3) -> bool:
    return absf(p.x)<.52 and p.z> -2.72 and p.z<.4

static func board_hit(p:Vector3) -> bool:
    return p.z< -2.55 and p.y>1.48 and p.y<2.5 and absf(p.x)<.55

static func support_y(z:float) -> float:
    # Includes the radius of the original ball.
    return .84+.385*clampf((.025-z)/2.72,0.,1.)

static func half_width(p:Vector3) -> float:
    if p.y>support_y(p.z)+.074:return .418
    return lerpf(.05,.31,clampf((.025-p.z)/.885,0.,1.))

static func caught(p:Vector3) -> bool:
    return inside(p) and p.z>.12 and p.y<1.1

# Two small unshaded meshes, rebuilt only when a number changes.
const MASK := [63,6,91,79,102,109,125,7,127,111,64]
var screens:Array[MeshInstance3D]=[]
var shown:=[-99,-99]

func bind(machine:Node3D) -> void:
    for id in ["timer","count"]:
        var at:=machine.find_child(id,true,false) as Node3D
        var digits:=MeshInstance3D.new()
        at.add_child(digits)
        var led:=StandardMaterial3D.new()
        led.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        led.cull_mode=BaseMaterial3D.CULL_DISABLED
        led.albedo_color=Color("6cfbff" if id=="timer" else "ff87c7")
        digits.material_override=led
        screens.append(digits)
    set_values(-1,0)

func set_values(seconds:int, points:int) -> void:
    for i in 2:
        var value:=clampi(seconds,-1,99) if i==0 else clampi(points,0,999)
        if shown[i]==value:continue
        shown[i]=value
        var chars:="--" if value<0 else ("%02d" if i==0 else "%03d")%value
        var mesh:=ImmediateMesh.new()
        mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
        for j in chars.length():
            var mask:int=MASK[10 if chars[j]=="-" else int(chars[j])]
            var x:=(j-(chars.length()-1)*.5)*.064
            var offsets:=[Vector2(0,.04),Vector2(.022,.02),Vector2(.022,-.02),Vector2(0,-.04),Vector2(-.022,-.02),Vector2(-.022,.02),Vector2.ZERO]
            for bit in 7:
                if (mask & (1<<bit))==0:continue
                var c:=Vector2(x,0)+Vector2(offsets[bit])
                var u:=Vector2(.0185,0) if bit in [0,3,6] else Vector2(0,.0165)
                var v:=u.orthogonal().normalized()*.0045
                for q:Vector2 in [c-u-v,c+u-v,c+u+v,c-u-v,c+u+v,c-u+v]:
                    mesh.surface_add_vertex(Vector3(q.x,q.y,0))
        mesh.surface_end()
        screens[i].mesh=mesh
