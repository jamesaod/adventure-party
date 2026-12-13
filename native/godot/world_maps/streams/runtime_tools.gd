extends RefCounted
static func prepare()->Dictionary:
 var folder=OS.get_user_data_dir()+"/stream-tools"
 DirAccess.make_dir_recursive_absolute(folder)
 for name in DirAccess.get_files_at("res://world_maps/streams"):
  if name.ends_with(".mjs"):
   var file=FileAccess.open(folder+"/"+name,FileAccess.WRITE)
   file.store_buffer(FileAccess.get_file_as_bytes("res://world_maps/streams/"+name));file.close()
 var node=OS.get_executable_path().get_base_dir()+"/node.exe"
 if not FileAccess.file_exists(node):node=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/streams/tools.json")).node
 return {"node":node,"bake":folder+"/bake.mjs"}
