extends SceneTree
func _initialize():call_deferred("run")
func metrics(scene:Node)->Dictionary:
 var result:Dictionary={"meshes":0,"bones":0,"animations":0,"textures":0}
 for node in scene.find_children("*","",true,false):
  if node is MeshInstance3D:
   result.meshes+=1
   for surface in node.mesh.get_surface_count():
    var material=node.get_active_material(surface)
    if material is StandardMaterial3D and material.albedo_texture!=null:result.textures+=1
  elif node is Skeleton3D:result.bones+=node.get_bone_count()
  elif node is AnimationPlayer:result.animations+=node.get_animation_list().size()
 return result
func run():
 var config=JSON.parse_string(FileAccess.get_file_as_string("res://workshop_runtime.json"))
 var file:String=config.repo+"/assets/workshop-units/wood-elf-archer/8958d3aeb3312a03342936a8b1b11750b8c9b0c5aba6d43d251d2c989b6bb644.fbx"
 var hash:=FileAccess.get_sha256(file)
 var doc:=FBXDocument.new();var state:=FBXState.new()
 if doc.append_from_file(file,state)!=OK:fail("Fixture FBX could not load");return
 var original=doc.generate_scene(state,60,false,false)
 var expected:=metrics(original)
 var result=preload("res://workshop_model_import.gd").convert(file)
 if result.has("error"):fail(result.error);return
 var gltf:=GLTFDocument.new();var converted:=GLTFState.new()
 if gltf.append_from_file(result.file,converted)!=OK:fail("Converted GLB could not load");return
 var scene=gltf.generate_scene(converted,60,false,false)
 var actual:=metrics(scene)
 if expected!=actual:fail("FBX conversion lost resources: "+str(expected)+" / "+str(actual));return
 if hash!=FileAccess.get_sha256(file):fail("Original FBX changed");return
 root.add_child(original);root.add_child(scene)
 var worst:=0.0
 for pose in 4:
  for model in [original,scene]:
   for skeleton in model.find_children("*","Skeleton3D",true,false):
    skeleton.reset_bone_poses()
    for bone in skeleton.get_bone_count():
     var angle:float=sin(float(String(skeleton.get_bone_name(bone)).hash()%1000))*float(pose)*.12
     skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone)*Quaternion(Vector3(1,2,3).normalized(),angle))
    skeleton.force_update_all_bone_transforms()
  await process_frame;await RenderingServer.frame_post_draw
  var before:=vertices(original);var after:=vertices(scene)
  if before.size()!=after.size():fail("FBX conversion changed skinned vertex layout");return
  for i in before.size():worst=maxf(worst,before[i].distance_to(after[i]))
 if worst>.002:fail("FBX skinned deformation changed: "+str(worst));return
 original.free();scene.free()
 print("PASS FBX skinned vertex roundtrip at four articulated poses; maximum error=",worst)
 print("PASS FBX derivative roundtrip preserves mesh/bone/animation/texture counts and original bytes: ",actual)
 quit()
func fail(message:String):push_error(message);quit(1)
func vertices(model:Node)->PackedVector3Array:
 var result:=PackedVector3Array()
 for mesh in model.find_children("*","MeshInstance3D",true,false):
  var posed:Mesh=mesh.bake_mesh_from_current_skeleton_pose() if mesh.skin!=null else mesh.mesh
  for surface in posed.get_surface_count():
   for vertex in posed.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:result.append(mesh.global_transform*vertex)
 return result
