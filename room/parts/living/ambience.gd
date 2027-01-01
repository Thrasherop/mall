extends RefCounted
## Bind once to the library, then forward the hall cycle's local solar hour.
var foliage=[]
var lamps=[]
var windows=[]
var ink=[]
var daylight:=1.0
var hour:=12.0:
    set(value):
        hour=fposmod(value,24.)
        daylight=smoothstep(-.17,.47,cos((hour-12.)*PI/12.))
        for mat in foliage:mat.set_shader_parameter("daylight",daylight)
        for mat in lamps:
            mat.emission_enabled=true
            mat.emission=Color("ffba68").lerp(Color("ffdc9d"),daylight)
            mat.emission_energy_multiplier=1.32-.81*daylight
        for mat in windows:
            mat.albedo_color=Color(.15,.24,.41,1).lerp(Color.WHITE,daylight)
            mat.roughness=.23+.17*(1.-daylight)
        for mat in ink:
            mat.emission_enabled=true
            mat.emission_texture=mat.albedo_texture
            mat.emission=Color("ffdfac")
            mat.emission_energy_multiplier=(1.-daylight)*.48
func bind(meshes:Dictionary):
    var seen={}
    for mesh in meshes.values():
        for j in mesh.get_surface_count():
            var src=mesh.surface_get_material(j)
            if not src is StandardMaterial3D:continue
            if seen.has(src):
                mesh.surface_set_material(j,seen[src])
                continue
            var key=src.resource_name.trim_prefix("Living_")
            var mat=src
            if key in ["mist","spray","frond","flame"]:
                mat=ShaderMaterial.new()
                if key=="flame":
                    mat.shader=preload("flame.gdshader")
                else:
                    mat.shader=preload("leaves.gdshader")
                    mat.set_shader_parameter("sheet",src.albedo_texture)
                    mat.set_shader_parameter("distant",key=="mist")
                    if key=="mist":mat.set_shader_parameter("drift",0.)
                    foliage.append(mat)
            elif key=="glow":lamps.append(mat)
            elif key=="window":windows.append(mat)
            elif key=="print":ink.append(mat)
            elif key=="shadow":mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
            seen[src]=mat
            mesh.surface_set_material(j,mat)
    hour=hour
    print("Living materials ",foliage.size()," foliage, ",lamps.size()," lights, ",windows.size()," glass, ",ink.size()," print")
