extends SceneTree
var state:int=8276
func random_unit()->float:
 state=(state*1664525+1013904223)&0xffffffff
 return float(state)/4294967296.0
func _initialize():
 var folder:=DirAccess.open("user://");var latest:="";var stamp:=0
 for name in folder.get_files():
  if name.begins_with("snow-init-") and FileAccess.get_modified_time("user://"+name)>stamp:latest=name;stamp=FileAccess.get_modified_time("user://"+name)
 var saved=FileAccess.open_compressed("user://"+latest,FileAccess.READ);var snapshot=saved.get_var()
 var k=preload("res://snow_kernel.gd").new()
 for key in snapshot:k.set(key,snapshot[key])
 k.random_source=random_unit
 for key in ["coats","eligible","limits","exposure"]:
  var file=FileAccess.open("res://../../.local/snow-bench-"+key+".bin",FileAccess.WRITE);file.store_buffer(snapshot[key]);file.close()
 var meta=FileAccess.open("res://../../.local/snow-bench.json",FileAccess.WRITE)
 meta.store_string(JSON.stringify({"size":k.size,"stride":k.stride,"total":k.missing_counts[2],"missing":Array(k.missing_counts)}));meta.close()
 for layer in 2:
  for field in ["missing","rows"]:
   var file=FileAccess.open("res://../../.local/snow-bench-"+field+str(layer)+".bin",FileAccess.WRITE);file.store_buffer(snapshot[field][layer].to_byte_array());file.close()
 var start:=Time.get_ticks_usec()
 for j in 131072:k.deposit((j*104729)%(k.size*k.size))
 var cpu:float=(Time.get_ticks_usec()-start)/1000.0
 start=Time.get_ticks_usec();var patch=k.take_patch();var pack:float=(Time.get_ticks_usec()-start)/1000.0
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(k.coats)
 print("GDSCRIPT_SAME_FIELD deposits=131072 loop_ms=",cpu," pack_ms=",pack," bytes=",patch.size()*4," hash=",hash.finish().hex_encode())
 quit()
