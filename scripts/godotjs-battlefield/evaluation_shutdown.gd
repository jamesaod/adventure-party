extends Node
var closing:=false
func _ready()->void:
 get_tree().set_auto_accept_quit(false)
func _notification(what:int)->void:
 if what==NOTIFICATION_WM_CLOSE_REQUEST:call_deferred("shutdown")
func shutdown()->void:
 if closing:return
 closing=true
 var host=get_node("/root/SnowJS")
 for child in get_tree().root.get_children():
  if child!=self and child!=host:child.queue_free()
 await get_tree().process_frame
 await get_tree().process_frame
 var deadline:=Time.get_ticks_msec()+10000
 while int(host.call("active_sessions"))>0 and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 var complete:=int(host.call("active_sessions"))==0
 print("EVALUATION_SHUTDOWN ",host.call("lifecycle_counts"))
 if not complete:push_error("Worker shutdown timed out")
 get_tree().quit(0 if complete else 1)
