extends RefCounted
## Called once in Rooms._entry after setting m.mouth, replacing the old forecourt and hedge.
static func install(m: Node3D, fr: Transform3D) -> void:
    var out := fr.translated_local(Vector3(0, 0, -float(m.DEEP)))
    m.stop(out.translated_local(Vector3(0,-.113,-9.0)),Vector3(17.4,.2,18.32))
    m.stop(out.translated_local(Vector3(0,3.9,-18.5)),Vector3(19,8,1))
    for side: float in [-1.0,1.0]:
        m.stop(out.translated_local(Vector3(side*9.1,3.9,-9.0)),Vector3(1,8,18.2))
        m.stop(out.translated_local(Vector3(side*9.6,3.9,-.1)),Vector3(2,8,.32))

## OR this into 'inside' for the entry in look_living.refresh, in the tile's frame.
static func inside(p: Vector3, depth: float) -> bool:
    return absf(p.x)<11.9 and p.z<=.35 and p.z>=-depth-21.0

## Optional collision for visible trunks and rocks. Pass t from the entry loop in look_living._group.
static func solid(m: Node3D, fr: Transform3D, id: String, t: Transform3D, size: Vector3) -> void:
    var p := fr.affine_inverse()*t.origin
    if absf(p.x)>10.1 or p.z < -float(m.DEEP)-19.6: return
    var scale_free := t.orthonormalized()
    if id=="boulder":
        m.stop(scale_free.translated_local(Vector3(.09,.31,-.05)*size),Vector3(1.35,.73,1.32)*size)
    elif id in ["pine","spruce","birch"]:
        for dx: float in ([-.36,.36] if id=="birch" else [0.0]):
            var width := .3 if id=="birch" else .44
            m.stop(scale_free.translated_local(Vector3(dx,2,0)*size),Vector3(width,4,width)*size)
