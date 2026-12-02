extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var scale=preload("res://render_scale.gd").AUTHORED_TO_WORLD
 # Align synthetic contacts to texel centers; dimensions use the current authored scale.
 var mask=load("res://grass_contact_mask.gd").new()
 var actor=load("res://actor.gd").new();root.add_child(actor);actor.set_process(false)
 actor.skeleton=Skeleton3D.new();actor.add_child(actor.skeleton)
 actor.skeleton.add_bone("LeftFoot");actor.grass_contact_bones.append(0)
 actor.ground_sampler=func(_x,_z):return 0.0
 actor.skeleton.set_bone_pose_position(0,Vector3(0.0625,0.1*scale,0.0625))
 mask.update_actors([actor]);assert(not mask.previous.is_empty())
 assert(mask.image.get_pixel(512,512).r>0.4)
 assert(mask.image.get_pixel(516,512).r==0,"Broad unit clearing returned")
 var revision=mask.revision;mask.update_actors([actor]);assert(mask.revision==revision)
 actor.skeleton.set_bone_pose_position(0,Vector3(0.0625,0.5*scale,0.0625));mask.update_actors([actor])
 assert(mask.previous.is_empty(),"Raised foot still suppresses grass")
 actor.skeleton.set_bone_pose_position(0,Vector3(2.0625,0.1*scale,0.0625));mask.update_actors([actor])
 assert(mask.image.get_pixel(512,512).r==0 and mask.image.get_pixel(528,512).r>0.4)
 actor.skeleton.add_bone("Spine");actor.grass_contact_bones.append(1)
 actor.skeleton.set_bone_pose_position(1,Vector3(0.0625,0.06*scale,0.0625))
 assert(actor.grass_contacts().size()==1)
 actor.action="death";assert(actor.grass_contacts().size()==2)
 mask.update_actors([]);assert(mask.image.get_pixel(528,512).r==0)
 actor.free();mask.free();print("GRASS_CONTACT_GATE_PASS: animated foot location, lifted foot, ground height, compact footprint, corpse contact and removal");quit()

