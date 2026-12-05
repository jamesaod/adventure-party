extends RefCounted
# Native format adapter. Preserve the FBX separately; GLB is a runtime derivative.
static func convert(file:String)->Dictionary:
 if file.get_extension().to_lower()=="glb":return {"file":file}
 if file.get_extension().to_lower()!="fbx":return {"error":"Choose a GLB or FBX model."}
 var source:=FBXDocument.new();var state:=FBXState.new()
 var error:=source.append_from_file(file,state)
 if error!=OK:return {"error":"FBX import failed: "+error_string(error)}
 var scene=source.generate_scene(state,60,false,false)
 if scene==null:return {"error":"FBX did not contain a scene."}
 # glTF export otherwise drops unweighted end/finger joints. Keep those bones
 # in the skin palette without changing any vertex weights or existing binds.
 for mesh in scene.find_children("*","MeshInstance3D",true,false):
  if mesh.skin==null:continue
  var skeleton=mesh.get_node_or_null(mesh.skeleton)
  if not skeleton is Skeleton3D:continue
  var skin:Skin=mesh.skin.duplicate()
  var present:Dictionary={}
  for bind in skin.get_bind_count():
   var name:StringName=skin.get_bind_name(bind)
   if not name.is_empty():present[name]=true
   elif skin.get_bind_bone(bind)>=0:present[skeleton.get_bone_name(skin.get_bind_bone(bind))]=true
  for bone in skeleton.get_bone_count():
   var name:StringName=skeleton.get_bone_name(bone)
   if not present.has(name):skin.add_named_bind(name,skeleton.get_bone_global_rest(bone).affine_inverse())
  mesh.skin=skin
 var destination:=GLTFDocument.new();var output:=GLTFState.new()
 error=destination.append_from_scene(scene,output)
 var folder:=ProjectSettings.globalize_path("user://workshop-converted-models")
 DirAccess.make_dir_recursive_absolute(folder)
 var converted:=folder.path_join(file.get_file().get_basename()+"-"+str(Time.get_ticks_usec())+".glb")
 if error==OK:error=destination.write_to_filesystem(output,converted)
 scene.free()
 if error!=OK:return {"error":"FBX conversion failed: "+error_string(error)}
 return {"file":converted,"sourceOriginal":file}
