extends SceneTree
func _initialize():
 var folder:=DirAccess.open("user://")
 for name in folder.get_files():
  if not name.begins_with("snow-init-"):continue
  var f=FileAccess.open_compressed("user://"+name,FileAccess.READ);var snapshot=f.get_var();var total:=0
  for key in snapshot:
   var value=snapshot[key];var bytes:=0
   if value is PackedByteArray:bytes=value.size()
   elif value is PackedFloat32Array or value is PackedInt32Array:bytes=value.size()*4
   elif value is Array:
    for part in value:
     if part is PackedInt32Array:bytes+=part.size()*4
   total+=bytes
   if bytes>1048576:print(key," MiB=",float(bytes)/1048576)
  print("NATIVE_PACKED_BASELINE_MIB=",float(total)/1048576," excludes snapshots, input grids, GPU, dictionaries, mesh buffers")
 quit()
