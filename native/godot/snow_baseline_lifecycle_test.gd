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
  v.outdoor_view.set_season("Winter")
  snow.command("depth",2.)
  await create_timer(.3).timeout
  while snow.gpu_trial.busy or not snow.commands.is_empty():await process_frame
  if pass_index==0:
   v.start_combat()
   var route:Dictionary={}
   for candidate in v.controller.legal_moves().values():
    if candidate.path.size()>=4:route=candidate;break
   assert(not route.is_empty());await v.move_selected(route.p,route.path)
   await create_timer(.3).timeout
   var unit:Dictionary=v.controller.selected();var actor=v.views[unit.id]
   captured=false;RenderingServer.call_on_render_thread(capture.bind(snow.gpu_trial))
   while not captured:await process_frame
   var before:=data.duplicate();captured=false
   unit.alive=false;v.begin_death(actor)
   while not actor.settled_death:await process_frame
   await create_timer(.3).timeout
   while snow.gpu_trial.busy or not snow.commands.is_empty():await process_frame
   RenderingServer.call_on_render_thread(capture.bind(snow.gpu_trial))
   while not captured:await process_frame
   var cut_count:=0
   for i in range(3,data.size(),4):
    if data[i]>before[i]:cut_count+=1
   print("BASELINE_CORPSE_NEW_CUTS ",cut_count)
   assert(cut_count>50,"Falling body failed to displace GPU snow")
   await process_frame
   root.get_texture().get_image().save_png("user://baseline-corpse.png")
   print("GPU_CORPSE_CONTACT_PASS cut_texels=",cut_count)
  app.show_setup();await process_frame;await process_frame
 print("GPU_AUTHORITY_LIFECYCLE_PASS two scene entries/exits")
 root.get_node("EvaluationShutdown").shutdown()
