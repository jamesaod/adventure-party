extends Node
var busy:=false
var pid:=-1
var library:=ProjectSettings.globalize_path("user://workshop-library")
# The test client owns a private workspace. Its DirAccess releases the library,
# sibling import/round-trip folders and layout files when the client is freed.
var _test_workspace:DirAccess
func use_temporary_library()->bool:
 _test_workspace=DirAccess.create_temp("adventure-party-workshop")
 if _test_workspace==null:
  push_error("Could not create isolated Workshop test directory")
  get_tree().quit(1)
  return false
 library=_test_workspace.get_current_dir().path_join("library")
 return true

func request(operation:Dictionary)->Dictionary:
 if busy:return {"ok":false,"error":"Workshop is busy"}
 busy=true
 var config:Dictionary
 if OS.has_feature("editor"):
  config=JSON.parse_string(FileAccess.get_file_as_string("res://workshop_runtime.json"))
 else:
  var base:=OS.get_executable_path().get_base_dir()
  config={"node":base.path_join("fallback/node.exe"),"repo":base.path_join("workshop")}
 var folder:=ProjectSettings.globalize_path("user://workshop-requests")
 DirAccess.make_dir_recursive_absolute(folder)
 var token:=str(Time.get_ticks_usec())+"-"+str(get_instance_id())
 var input:=folder.path_join(token+".request.json");var output:=folder.path_join(token+".response.json")
 operation.library=library
 var file:=FileAccess.open(input,FileAccess.WRITE)
 if file==null:busy=false;return {"ok":false,"error":"Cannot write Workshop request"}
 file.store_string(JSON.stringify(operation));file.close()
 pid=OS.create_process(config.node,[str(config.repo).path_join("scripts/native-workshop-rpc.mjs"),input,output],false)
 if pid<0:busy=false;return {"ok":false,"error":"Cannot start packaged Workshop service"}
 var deadline:=Time.get_ticks_msec()+300000
 while not FileAccess.file_exists(output) and OS.is_process_running(pid) and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 if Time.get_ticks_msec()>=deadline and OS.is_process_running(pid):OS.kill(pid)
 var result:Dictionary={"ok":false,"error":"Workshop service exited without a result"}
 if FileAccess.file_exists(output):
  var parsed=JSON.parse_string(FileAccess.get_file_as_string(output))
  if parsed is Dictionary:result=parsed
  DirAccess.remove_absolute(output)
 DirAccess.remove_absolute(input)
 pid=-1;busy=false
 return result
func _exit_tree()->void:
 # The one-shot service finishes its atomic save/build even if the window closes.
 # Killing it mid-transaction could leave an exclusive project lock behind.
 pid=-1
