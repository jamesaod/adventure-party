extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(1630,1160)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":2},{"unit_id":"orc-warrior-flail","team":"hostile","count":2 if "--small-roster" in OS.get_cmdline_user_args() else 24}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false
 var at:=Vector3.ZERO
 for a in v.actors:at+=a.position
 v.combat_camera.manual();v.combat_camera.focus(at/v.actors.size())
 print("PROFILE_VIEW ",v.get_viewport().size," camera=",v.camera.size)
 var vp=v.get_viewport();RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(),true)
 for label in ["sample","grass_contacts"]:
  var stamp_cpu:=Time.get_ticks_usec()
  for repeat in 3:
   for a in v.actors:a.call(label)
  print("ORC_CPU ",label," ms=",(Time.get_ticks_usec()-stamp_cpu)/3000.)
 for mode in ["baseline","paused_actors","hidden_actors","no_grass","hidden_outdoor"]:
  for a in v.actors:
   a.paused=mode!="baseline"
   a.visible=mode not in ["hidden_actors","hidden_outdoor"]
  if mode=="no_grass":v.outdoor_view.get_node("Grass").hide()
  if mode=="hidden_outdoor":v.outdoor_view.hide();v.outdoor_view.set_process(false)
  for i in 45:await process_frame
  var times:Array=[];var gpu:Array=[];var cpu:Array=[];var stamp:=Time.get_ticks_usec()
  for i in 40:
   await process_frame
   var now:=Time.get_ticks_usec();times.append((now-stamp)/1000.);stamp=now
   gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
   cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()))
  times.sort();gpu.sort();cpu.sort()
  print("ORC_PROFILE ",mode," frame_ms=",times[20]," gpu_ms=",gpu[20]," render_cpu_ms=",cpu[20])
 root.get_node("EvaluationShutdown").shutdown()
