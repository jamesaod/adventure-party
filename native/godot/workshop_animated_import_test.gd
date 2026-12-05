extends SceneTree
func _initialize():call_deferred("run")
func run():
 var config=JSON.parse_string(FileAccess.get_file_as_string("res://workshop_runtime.json"))
 var file:String=config.repo+"/assets/animations/throwing/goalie-throw.fbx"
 var hash:=FileAccess.get_sha256(file)
 var doc:=FBXDocument.new();var state:=FBXState.new()
 if doc.append_from_file(file,state)!=OK:fail("FBX failed");return
 var original=doc.generate_scene(state,60,false,false)
 var result=preload("res://workshop_model_import.gd").convert(file)
 if result.has("error"):fail(result.error);return
 var gltf:=GLTFDocument.new();var converted:=GLTFState.new()
 if gltf.append_from_file(result.file,converted)!=OK:fail("GLB failed");return
 var scene=gltf.generate_scene(converted,60,false,false)
 root.add_child(original);root.add_child(scene)
 var players:Array=[original.find_children("*","AnimationPlayer",true,false)[0],scene.find_children("*","AnimationPlayer",true,false)[0]]

 var animations:Array=[]
 for player in players:
  for name in player.get_animation_list():
   if name!="RESET":animations.append(name);break
 if animations.size()!=2:fail("Animation lost in conversion");return
 var duration:float=players[0].get_animation(animations[0]).length
 if absf(duration-players[1].get_animation(animations[1]).length)>.001:fail("Animation duration changed");return
 var worst:=0.0
 for fraction in [0.0,.25,.5,.75,1.0]:
  for i in 2:
   players[i].play(animations[i]);players[i].seek(duration*fraction,true);players[i].pause()
  for skeleton in original.find_children("*","Skeleton3D",true,false):
   skeleton.force_update_all_bone_transforms()
   for bone in skeleton.get_bone_count():
    var other=scene.find_child(skeleton.get_bone_name(bone),true,false)
    if not other is Node3D:fail("Animated bone node lost: "+str(skeleton.get_bone_name(bone)));return
    var a:Transform3D=skeleton.global_transform*skeleton.get_bone_global_pose(bone);var b:Transform3D=other.global_transform
    worst=maxf(worst,a.origin.distance_to(b.origin))
    for axis in 3:worst=maxf(worst,a.basis[axis].distance_to(b.basis[axis]))
 if worst>.002 or FileAccess.get_sha256(file)!=hash:fail("Animated FBX differs: "+str(worst));return
 original.free();scene.free();print("PASS animated FBX source/GLB five sampled poses; maximum transform error=",worst);quit()
func fail(message:String):push_error(message);quit(1)
