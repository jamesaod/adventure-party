extends SceneTree
var data:PackedByteArray
var captured:=false
func _initialize():call_deferred("run")
func capture(owner)->void:data=owner.gpu.snapshot();captured=true
func run():
 create_timer(180).timeout.connect(func():push_error("GPU_LIFECYCLE_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 for pass_index in 2:
  app.launch_encounter(true);app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await process_frame
  var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
  while not snow.ready_field:await process_frame
  assert(snow.gpu_trial!=null)
  snow.command("depth",2.)
  for j in 12:await process_frame
  if pass_index==0:
   var unit:Dictionary=v.controller.selected();var actor=v.views[unit.id]
   captured=false;RenderingServer.call_on_render_thread(capture.bind(snow.gpu_trial))
   while not captured:await process_frame
   var before:=data.duplicate();captured=false
   unit.alive=false;v.begin_death(actor)
   while not actor.settled_death:await process_frame
   for j in 12:await process_frame
   RenderingServer.call_on_render_thread(capture.bind(snow.gpu_trial))
   while not captured:await process_frame
   var cut_count:=0
   for i in range(3,data.size(),4):
    if data[i]>before[i]:cut_count+=1
   assert(cut_count>50,"Falling body failed to displace GPU snow")
   print("GPU_CORPSE_CONTACT_PASS cut_texels=",cut_count)
  app.show_setup();await process_frame;await process_frame
 print("GPU_AUTHORITY_LIFECYCLE_PASS two scene entries/exits")
 root.get_node("EvaluationShutdown").shutdown()
