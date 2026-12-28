extends RefCounted

# Build from a fitted staging character. pawn defines authored coordinates.
# The caller owns the player and any live or baked cloth driver.
static func build(c,pawn,unit):
    if c.zones_dirty:c.apply_zones()
    var model=Node3D.new()
    unit.add_child(model)
    var inv=pawn.global_transform.affine_inverse() if pawn is Node3D else Transform3D.IDENTITY
    var rigs={}
    var main=c.parts.Gathered.get_parent()
    var followers=[]
    for src in c.actor.find_children("*","MeshInstance3D",true,false):
        if src.has_meta("combat_copy") or not src.is_visible_in_tree() or not src.mesh:continue
        var dst=MeshInstance3D.new()
        if src==c.long_cloth.cloth:dst.name="Hem"
        if src==c.travel_cloak:dst.name="Standard"
        if src==c.parts.SylvanCloak:dst.name="ElfCape"
        if src==c.parts.ArcaneMantle:dst.name="Cloak"
        var sk=src.get_node_or_null(src.skeleton)
        if sk is Skeleton3D and src.skin:
            if not rigs.has(sk):
                var rig=Skeleton3D.new()
                model.add_child(rig)
                rig.transform=inv*sk.global_transform
                for i in sk.get_bone_count():rig.add_bone(sk.get_bone_name(i))
                for i in sk.get_bone_count():
                    rig.set_bone_parent(i,sk.get_bone_parent(i))
                    rig.set_bone_rest(i,sk.get_bone_rest(i))
                    rig.set_bone_pose(i,sk.get_bone_pose(i))
                rigs[sk]=rig
            rigs[sk].add_child(dst)
            dst.skin=src.skin
            dst.skeleton=NodePath("..")
            if src==c.parts.get("EverydayLinen") or src==c.parts.get("WorkLinen"):
                dst.skin=src.skin.duplicate()
                preload("res://creator/everyday_linen.gd").follow(dst,rigs[sk])
            dst.transform=sk.global_transform.affine_inverse()*src.global_transform
        else:
            model.add_child(dst)
            dst.transform=inv*src.global_transform
            var parent=src.get_parent()
            while parent!=c.actor and not parent is BoneAttachment3D:parent=parent.get_parent()
            if parent is BoneAttachment3D:followers.append([dst,parent.bone_name])
        dst.mesh=preload("res://creator/character_detail.gd").combat(c,src)
        for i in src.mesh.get_surface_count():
            var mat=src.get_active_material(i)
            if mat is ShaderMaterial:
                var fresh=ShaderMaterial.new()
                fresh.shader=mat.shader
                for u in mat.shader.get_shader_uniform_list():
                    var value=mat.get_shader_parameter(u.name)
                    if value!=null:fresh.set_shader_parameter(u.name,value)
                if src==c.locks:fresh.set_shader_parameter("rigid_cut",true)
                mat=fresh
            if mat:dst.set_surface_override_material(i,mat.duplicate() if mat is StandardMaterial3D else mat)
        for i in src.get_blend_shape_count():dst.set_blend_shape_value(i,src.get_blend_shape_value(i))
    var body_rig=rigs[main]
    if not c.shoulder_width.adjustments.is_empty():
        var modifier=c.ShoulderWidth.new()
        modifier.adjustments=c.shoulder_width.adjustments.duplicate(true)
        body_rig.add_child(modifier)
    for pair in followers:
        var att=BoneAttachment3D.new()
        body_rig.add_child(att)
        att.bone_name=pair[1]
        var offset=(body_rig.transform*body_rig.get_bone_global_pose(body_rig.find_bone(pair[1]))).affine_inverse()*pair[0].transform
        pair[0].reparent(att,false)
        pair[0].transform=offset
    var lib=AnimationLibrary.new()
    for mode in [0,2,4]:
        c.play(mode,0)
        var anim=c.player.get_animation(c.player.assigned_animation).duplicate()
        for track in range(anim.get_track_count()-1,-1,-1):
            var path=anim.track_get_path(track)
            var bone=path.get_concatenated_subnames()
            if bone=="" or body_rig.find_bone(bone)<0:
                anim.remove_track(track)
            else:anim.track_set_path(track,NodePath(str(model.get_path_to(body_rig))+":"+str(bone)))
        lib.add_animation(["Stand","","Walk","","Run"][mode],anim)
    var ap=AnimationPlayer.new()
    ap.name="Idle"
    model.add_child(ap)
    ap.process_mode=Node.PROCESS_MODE_ALWAYS
    ap.add_animation_library("",lib)
    ap.play("Stand")
    ap.seek(.11,true)
    ap.active=false
    var sleeves=[]
    var silver=[]
    for dst in body_rig.get_children():
        if not dst is MeshInstance3D:continue
        for i in dst.mesh.get_surface_count():
            var mat=dst.get_active_material(i)
            if mat is ShaderMaterial and mat.get_shader_parameter("head_space")!=null:silver.append(mat)
            if mat is ShaderMaterial and mat.get_shader_parameter("displacement")!=null and mat.get_shader_parameter("fullness")!=null:
                sleeves.append(mat)
                sleeve(body_rig,mat)
        if dst.mesh.get_blend_shape_count()>0 and dst.find_blend_shape_by_name("Gather_L")>=0:
            var cloth=dst
            var rig_ref=body_rig
            rig_ref.skeleton_updated.connect(func():
                for side in ["_L","_R"]:
                    var a=rig_ref.get_bone_global_pose(rig_ref.find_bone("UpperLeg"+side)).origin
                    var b=rig_ref.get_bone_global_pose(rig_ref.find_bone("LowerLeg"+side)).origin
                    var forward=(rig_ref.transform.basis*(b-a)).normalized().z
                    cloth.set_blend_shape_value(cloth.find_blend_shape_by_name("Gather"+side),smoothstep(.08,.91,forward))
            )
    if not sleeves.is_empty():
        body_rig.skeleton_updated.connect(func():
            for material in sleeves:sleeve(body_rig,material)
            for material in silver:
                for bone in ["Head","Spine_03"]:
                    var b=body_rig.find_bone(bone)
                    var local=body_rig.transform
                    material.set_shader_parameter("head_space" if bone=="Head" else "to_chest",local*body_rig.get_bone_global_rest(b)*body_rig.get_bone_global_pose(b).affine_inverse()*local.affine_inverse())
        )

    return model
static func sleeve(rig,mat):
    var space=rig.transform
    for side in ["L","R"]:
        var b=rig.find_bone("Elbow_"+side)
        var xf=space*rig.get_bone_global_pose(b)*rig.get_bone_global_rest(b).affine_inverse()*space.affine_inverse()
        var s=1. if side=="L" else -1.
        mat.set_shader_parameter("elbow_"+side.to_lower(),xf*Vector3(s*.54,1.431,-.039))
        mat.set_shader_parameter("wrist_"+side.to_lower(),xf*Vector3(s*.78,1.431,-.039))
