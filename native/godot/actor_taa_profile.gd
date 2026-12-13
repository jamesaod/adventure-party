extends SceneTree
var app
var view
var hud
var actor
var origin:Vector3
var clock:=0.
func _initialize():call_deferred("run")
func tick():
 clock+=1./60.
 actor.position=origin+Vector3(sin(clock)*.8,0,cos(clock)*.3)
 actor.clock+=1./60.;actor.sample()
 await process_frame
func run():
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 view=app.preview;view.ai.enabled=false
 var button=app.find_child("CombatTAA",true,false);hud=button.get_parent()
 while not hud.has_method("set_actor_taa"):hud=hud.get_parent()
 actor=view.actors[0];origin=actor.position;actor.set_action("move")
 RenderingServer.viewport_set_measure_render_time(hud.world.get_viewport_rid(),true)
 var results=[]
 for pass_index in 2:
  for mode in ["MSAA4","TAA_plain","TAA_cleanup"]:
   if mode=="MSAA4":hud.set_actor_taa(false)
   elif mode=="TAA_plain":hud.set_actor_taa(true);hud.taa_cleanup.enabled=false
   else:hud.taa_cleanup.enabled=true;hud.taa_cleanup.profile_enabled=true
   for i in 90:await tick()
   var times=[];var gpu=[];var mask_times=[];var last=Time.get_ticks_usec()
   for i in 180:
    await tick()
    var now=Time.get_ticks_usec();times.append((now-last)/1000.);last=now
    gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(hud.world.get_viewport_rid()))
    if mode=="TAA_cleanup":mask_times.append(hud.taa_cleanup.mask_gpu_ms)
   times.sort();gpu.sort()
   var row={"pass":pass_index,"mode":mode,"frame_median_ms":times[90],"frame_p95_ms":times[171],"gpu_median_ms":gpu[90]}
   if not mask_times.is_empty():mask_times.sort();row["mask_gpu_median_ms"]=mask_times[mask_times.size()/2]
   results.append(row);print("AA_PROFILE ",JSON.stringify(row))
 var f=FileAccess.open("user://actor-taa-profile.json",FileAccess.WRITE);f.store_string(JSON.stringify(results,"  "));f.close()
 root.get_node("EvaluationShutdown").shutdown()
