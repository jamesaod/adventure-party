extends RefCounted

# Authored on the creator skeleton. Only load the selected fit.
const LABELS = {
    "MailGambeson": "Chainmail over Gambeson",
    "BrassMail": "Chainmail with Brass Trim",
    "ScaleMail": "Scale Mail (Female)",
    "Ashscale": "Ashscale Mail"
}
const BASE = {"Torso":"BaseTorso", "Legs":"Legs", "Gloves":"Hands", "Boots":"Boots",
    "Belt":"", "Tabard":"", "Tassets":"", "Pouches":"", "Cape":""}
const PIECES = {
    "MailGambeson":["gambeson","steel","belt","binding","hardware"],
    "BrassMail":["steel","brass"],
    "Ashscale":["coat"],
    "ScaleMail":["lining","leather","scales","apron","left","right"]
}

const TASSETS = ["Mail_apron","Mail_left","Mail_right"]
var current = ""
var fit_sex = -1
var layers = {}
var body
var panel_motion = Callable()
var covered = {}

const GUARD = {"Boots":"ScaleGuardBoots", "Legs":"ScaleGuardLeggings"}

func register_guard_parts(c):
    for slot in GUARD:
        var id=GUARD[slot]
        var options=c.spec.slots[slot]
        # Keep female-only options at the end of each selector.
        options.insert(options.find("FieldHighBoots" if slot=="Boots" else "Gathered"),id)
        c.spec.labels[id]="ScaleGuard boots" if slot=="Boots" else "ScaleGuard leggings"
        c.spec.maleParts.append(id)
        for sex in 2:
            var src=c.parts.Boots if slot=="Boots" else c.variants[sex].BaseLegs
            var part=copy_instance(src,("Male" if sex else "")+id)
            part.mesh=load("res://creator/mail/%s_%s.res" % [id,"male" if sex else "female"])
            if slot=="Legs":
                part.set_surface_override_material(0,part.mesh.surface_get_material(0).duplicate())
            part.hide()
            c.variants[sex][id]=part
            if sex==0:c.parts[id]=part

func compatible(slot,id):
    return id==BASE[slot] or (GUARD.has(slot) and id==GUARD[slot])

func sync(c):
    c.parts.ScaleGuardLeggings.get_surface_override_material(0).set_shader_parameter("under_armor",LABELS.has(c.gear.get("Armor","")))
    # Keep the complete fitted body for the silhouette and the next outfit.
    for slot in covered:
        var entry=covered[slot]
        if c.parts[BASE[slot]]==entry.source and c.gear[slot]==BASE[slot]:
            entry.source.show()
    var id=c.gear.get("Armor","")
    if not LABELS.has(id):id=""
    var cover_legs=id!="" and c.gear.get("Legs")=="Legs"
    if cover_legs==covered.has("Legs") and id==current and (id=="" or (body==c.parts.BaseTorso and fit_sex==c.body_select.selected)):
        if id=="ScaleMail":show_guards(c)
        return
    panel_motion=Callable()
    for entry in covered.values():
        entry.node.hide()
        entry.node.free()
    covered.clear()
    for part in layers.values():
        c.zone_sources.erase(part)
        part.hide()
        part.free()
    layers.clear()
    fit_sex=c.body_select.selected
    current=id
    body=c.parts.BaseTorso
    if not current:return
    var bind_skin=body.get_meta("morph_original_skin",body.skin)
    var sex="male" if c.body_select.selected else "female"
    for piece in PIECES[current]:
        var source=c.parts.Tassets if piece in ["left","right"] else body
        var part=copy_instance(source,"Mail_"+piece)
        part.mesh=load("res://creator/mail/%s_%s_%s.res" % [current,sex,piece])
        layers[part.name]=part
    cover(c,"Torso")
    if cover_legs:cover(c,"Legs")
    if current=="Ashscale":
        var coat=layers.Mail_coat
        coat.skin=bind_skin.duplicate()
        var first=coat.skin.get_bind_count()
        assert(first==49)
        for j in 4:coat.skin.add_named_bind("Hips",bind_skin.get_bind_pose(1))
        panel_motion=ashscale_pose.bind(body.get_parent(),coat.skin,first,fit_sex)
        panel_motion.call()
    if current=="ScaleMail":
        var skirts=[]
        for part in [layers.Mail_lining,layers.Mail_leather]:
            part.skin=bind_skin.duplicate()
            for i in 2:part.skin.add_named_bind("Hips",bind_skin.get_bind_pose(0))
            skirts.append(part.skin)
        var apron=layers.Mail_apron
        apron.skin=bind_skin.duplicate()
        # One fixed hip bind for the straps and a rotating bind below the buckle.
        apron.skin.add_named_bind("Hips",bind_skin.get_bind_pose(0))
        for key in TASSETS:layers[key].material_override=layers.Mail_scales.mesh.surface_get_material(0)
        show_guards(c)
        var links={}
        for i in body.skin.get_bind_count():links[str(body.skin.get_bind_name(i))]=i
        panel_motion=panels.bind(body.get_parent(),body.skin,links,apron.skin,skirts,body.skin.get_bind_count())

func show_guards(c):
    for key in TASSETS:layers[key].visible=c.gear.get("Tassets","")=="ScaleTassets"

func copy_instance(source,label):
    var part=MeshInstance3D.new()
    part.name=label
    source.get_parent().add_child(part)
    part.transform=source.transform
    part.skin=source.get_meta("morph_original_skin",source.skin)
    part.skeleton=source.skeleton
    return part

func cover(c,slot):
    var source=c.parts[BASE[slot]]
    covered[slot]={"source":source,"node":copy_instance(source,"MailUnder"+slot),"last":null}

func finish_fit(c):
    # Cut by bind coordinates so changing proportions cannot move the cut line.
    for slot in covered:
        var entry=covered[slot]
        var source=entry.source
        entry.node.visible=source.visible
        entry.node.skin=source.skin
        source.hide()
        if entry.last==source.mesh:continue
        entry.last=source.mesh
        var original=c.zone_sources.get(source,[source.mesh])[0]
        var result=ArrayMesh.new()
        for s in (1 if slot=="Torso" else source.mesh.get_surface_count()):
            var data=source.mesh.surface_get_arrays(s)
            var points=original.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
            if slot=="Torso" and c.body_select.selected==0 and c.female.surfaces.has("BaseTorso"):
                points=c.female.rest_vertices("BaseTorso",s)
            elif slot=="Torso" and c.body_select.selected==1 and c.male.surfaces.has("BaseTorso"+str(s)):
                points=c.male.surfaces["BaseTorso"+str(s)][0]
            var indices=data[Mesh.ARRAY_INDEX]
            if indices==null:indices=PackedInt32Array(range(points.size()))
            var keep=PackedInt32Array()
            var brass=current=="BrassMail"
            for t in range(0,indices.size(),3):
                for j in 3:
                    var p=points[indices[t+j]]
                    if slot=="Legs":
                        if p.y>=.801:continue
                    elif current=="Ashscale":
                        # Keep only exposed forearms and the neck inside the short gorget.
                        var neck=p.y>1.581 and absf(p.x)<.055
                        if neck:
                            for k in 3:
                                if absf(points[indices[t+k]].x)>=.095:neck=false
                        if absf(p.x)<=.435 and not neck:continue
                    elif not ((p.y>(1.502 if brass else 1.561) and absf(p.x)<.082) or absf(p.x)>(.522 if brass else .696)):
                        continue
                    keep.append_array(indices.slice(t,t+3))
                    break
            if keep.is_empty():continue
            data[Mesh.ARRAY_INDEX]=keep
            if slot=="Legs":
                var verts=data[Mesh.ARRAY_VERTEX]
                for i in verts.size():
                    var v=verts[i]
                    var ease=smoothstep(.62,.765,points[i].y)
                    v.x*=1.-.075*ease
                    v.z=lerpf(v.z,(v.z+.02)*.83-.02,ease)
                    verts[i]=v
                data[Mesh.ARRAY_VERTEX]=verts
            result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
            result.surface_set_material(result.get_surface_count()-1,source.get_active_material(s))
        entry.node.mesh=result

func panels(rig,skin,links,front,skirts,back_id):
    var hip=links.Hips
    var rest=skin.get_bind_pose(hip)
    var pelvis=rig.get_bone_global_pose(rig.find_bone("Hips"))*rest
    var lift=0.
    for limb in ["UpperLeg_L","UpperLeg_R"]:
        var delta=pelvis.affine_inverse()*rig.get_bone_global_pose(rig.find_bone(limb))*skin.get_bind_pose(links[limb])
        var down=delta.basis*Vector3.DOWN
        lift=maxf(lift,atan2(down.z,-down.y))
    var pivot=Vector3(0,.920,.103)
    var rot=Basis(Vector3.RIGHT,-clampf((lift-.11)*1.05,0.,1.25))
    var skirt_pose=rest*Transform3D(rot,pivot-rot*pivot)
    var pin=Vector3(0,.951,.130)
    front.set_bind_pose(back_id,rest*Transform3D(rot,pin-rot*pin))
    var trail=0.
    for limb in ["UpperLeg_L","UpperLeg_R"]:
        var delta=pelvis.affine_inverse()*rig.get_bone_global_pose(rig.find_bone(limb))*skin.get_bind_pose(links[limb])
        var down=delta.basis*Vector3.DOWN
        trail=maxf(trail,atan2(-down.z,-down.y))
    pivot=Vector3(0,.87,-.17)
    rot=Basis(Vector3.RIGHT,clampf(trail*.87+lift*.18,0.,.95))
    for coat in skirts:
        coat.set_bind_pose(back_id,rest*Transform3D(rot,pivot-rot*pivot))
        coat.set_bind_pose(back_id+1,skirt_pose)


# Match the fine-scale review coat with two panel and two side binds.
func ashscale_pose(rig,skin,first,sex):
    var rest=skin.get_bind_pose(1)
    var hips=rig.get_bone_global_pose(rig.find_bone("Hips"))*rest
    var lift=0.
    var trail=0.
    var stance=0.
    for id in [39,44]:
        var bone=rig.find_bone(skin.get_bind_name(id))
        var delta=hips.affine_inverse()*rig.get_bone_global_pose(bone)*skin.get_bind_pose(id)
        var down=delta.basis*Vector3.DOWN
        var sign_x=1. if id==44 else -1.
        var pin=Vector3(sign_x*.099,.9025,-.02)
        var angle=atan2(down.z,-down.y)
        var spread=atan2(sign_x*down.x,Vector2(down.y,down.z).length())
        var outward=maxf(0.,spread-.045)
        var open=smoothstep(.10,.39,outward)
        stance=maxf(stance,open)
        var lateral=Basis(Vector3(0,0,1),sign_x*outward)
        var swing=Basis(Vector3.RIGHT,-angle)
        var rot_side=swing*lateral
        var anchor=delta*pin+Vector3(sign_x*outward*.022+open*.009,open*.009,open*.030)
        skin.set_bind_pose(first+(2 if id==39 else 3),rest*Transform3D(rot_side,anchor-rot_side*pin))
        lift=maxf(lift,angle)
        trail=maxf(trail,atan2(-down.z,-down.y))
    for j in 2:
        var pivot=Vector3(0,.928 if j else .883,.105 if j else (-.128 if sex else -.17))
        var stride=smoothstep(.45,1.05,lift)
        var forward=clampf(maxf(lift*.56,lift*1.14-.171)+stride*(.082 if sex else .042)+stance*.102,0.,1.13)
        var rot=Basis(Vector3.RIGHT,-forward if j else clampf(trail*.9+forward*.07,0.,.91))
        var ease=Vector3(0,.009,.013)*(stride+stance) if j else Vector3.ZERO
        skin.set_bind_pose(first+j,rest*Transform3D(rot,pivot-rot*pivot+ease))
