extends SceneTree
func _initialize():call_deferred("run")
func run():
 var bridge=root.get_node("SnowJS").call("get_bridge")
 var thread:=Thread.new();thread.start(check.bind(bridge))
 while thread.is_alive():await process_frame
 var passed=thread.wait_to_finish();bridge.close()
 while int(root.get_node("SnowJS").call("active_sessions"))>0:await process_frame
 quit(0 if passed else 1)
func check(bridge)->bool:
 var k=load("res://snow_kernel.gd").new();k.v8_bridge=bridge;k.size=128;k.bounds=Vector4(-10,-10,20,20)
 k.eligible.resize(128*128);k.eligible.fill(1);k.coats.resize(128*128*4);k.limits.resize(128*128*3);k.limits.fill(255)
 k.blend_table.resize(256)
 for i in 256:k.blend_table[i]=k.blend(i)
 k.coats[3]=123
 var sets:Array=[[{"x":0.0,"y":0.0,"radius":3.0,"core":0.12,"irregular":true},{"x":2.0,"y":1.0,"radius":2.0,"core":0.2,"irregular":true}],[],[{"x":-9.0,"y":9.0,"radius":4.0,"core":0.2,"irregular":true}]]
 for id in sets.size():
  k.update_shelter(sets[id])
  var expected:=FileAccess.get_file_as_bytes("res://generated/canopy-%d.bin"%id)
  if bridge.failed or k.exposure!=expected or k.coats[3]!=123:push_error("CANOPY_RUNTIME_MISMATCH "+str(id));return false
  var revision:int=k.helper_revision;k.update_shelter(sets[id])
  if k.helper_revision!=revision:push_error("Unchanged canopy rebuilt");return false
 print("CANOPY_RUNTIME_PASS add/remove/edge exposure exact; retained compaction; unchanged canopy skips rebuild")
 return true
