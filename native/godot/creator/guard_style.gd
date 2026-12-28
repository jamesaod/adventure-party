extends RefCounted

var eyes
var face
var bob
var lash_node

func clear_face():
    if is_instance_valid(lash_node):lash_node.free()
    lash_node=null
    face=null
    eyes=null

func fit_face(c):
    var source=load("res://creator/mail/GuardFace.res")
    var fitted=ArrayMesh.new()
    for s in source.get_surface_count():
        var a=source.surface_get_arrays(s)
        c.blend_neck(a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_NORMAL])
        fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        fitted.surface_set_material(s,source.surface_get_material(s))
    c.fitted_head.mesh=fitted
    face=ShaderMaterial.new()
    face.shader=load("res://creator/guard_skin.gdshader")
    for s in c.fitted_head.mesh.get_surface_count():
        c.fitted_head.set_surface_override_material(s,face)
    eyes=ShaderMaterial.new()
    eyes.shader=load("res://creator/guard_eyes.gdshader")
    for m in c.portrait.find_children("*","MeshInstance3D",true,false):
        if m.name.begins_with("Std_Eye"):m.material_override=eyes
        elif m.name.to_lower().begins_with("brow") or m.name.begins_with("iris") or m.name.begins_with("white") or m.name.begins_with("dark"):m.hide()
    lashes(c)

func fit_hair(c):
    c.locks.mesh=load("res://creator/mail/GuardHair.res")
    bob=ShaderMaterial.new()
    bob.shader=load("res://creator/guard_hair.gdshader")
    bob.set_shader_parameter("rigid_cut",true)
    c.locks.set_surface_override_material(0,bob)
    c.hair_colors.append(bob)

func colors(c):
    if face:
        face.set_shader_parameter("skin_color",c.dyes.Skin[1].color)
        face.set_shader_parameter("lip_color",c.lip_tint())
        face.set_shader_parameter("wearing_bob",c.cut==17 and c.locks.visible)
        face.set_shader_parameter("brow_color",c.dyes.Hair[1].color)
        eyes.set_shader_parameter("eye_color",c.dyes.Eyes[1].color)

func lashes(c):
    var st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rng=RandomNumberGenerator.new()
    rng.seed=471
    for side in [-1.,1.]:
        for i in 29:
            var t=i/28.
            var x=21.+24.*t
            var y=5.86-.026*(x-33.)*(x-33.)+.024*(x-31.)
            var z=65.4-.032*(x-31.)*(x-31.)
            var root=Vector3((x-2.25)*side,y,z)
            var l=(2.28+t*2.3)*rng.randf_range(.78,1.28)
            var tip=root+Vector3(side*(t-.23)*4.1,l*.82,l*.86)
            for pt in [root+Vector3(0,-.49,0),root+Vector3(.72*side,.27,0),tip]:
                st.set_normal(Vector3.BACK)
                st.add_vertex(pt*.001)
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color("211917")
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    st.set_material(mat)
    var item=MeshInstance3D.new()
    item.name="Lashes"
    item.mesh=st.commit()
    c.socket.add_child(item)
    lash_node=item

