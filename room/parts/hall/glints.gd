extends MeshInstance3D
# One group of soft spots per hall. Front strips shine onto the plaster in surface.gdshader.
var material := ShaderMaterial.new()
func setup(count: int, M: Dictionary):
    var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://parts/hall/night.json"))
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for f in range(1,count+1):
        var y: float=f*M.storey.height-M.storey.slab-.045
        for p: Array in data[str(4 if f==count else f+1)]:
            quad(st,Vector3(p[0],y,p[1]),1.02,.94)
    for p: Array in data.beam:
        quad(st,Vector3(p[0],count*M.storey.height+p[1],p[2]),.78,1.)
    mesh=st.commit()
    material.shader=load("res://parts/hall/materials/glints.gdshader")
    material_override=material
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    visible=false
func quad(st: SurfaceTool,center: Vector3,r: float,strength: float):
    for k in [0,1,2,0,2,3]:
        var uv: Vector2=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN][k]
        st.set_uv(uv)
        st.set_color(Color(strength,1.,1.))
        st.add_vertex(center+Vector3(uv.x-.5,0.,uv.y-.5)*r*2.)
