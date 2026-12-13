extends Node
var hud
var view
var results:Array=[]
func _ready():call_deferred("run")
func measure(label:String)->void:
 for i in 60:await get_tree().process_frame
 var times:Array=[];var gpu:Array=[];var cpu:Array=[]
 var stamp:=Time.get_ticks_usec()
 for i in 120:
  await get_tree().process_frame
  if not is_instance_valid(hud) or not is_instance_valid(hud.world):push_error("Benchmark scene lost");get_tree().quit(1);return
  var now:=Time.get_ticks_usec();times.append((now-stamp)/1000.0);stamp=now
  gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(hud.world.get_viewport_rid()))
  cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(hud.world.get_viewport_rid()))
 times.sort();gpu.sort();cpu.sort()
 var row:Dictionary={"label":label,"frame_p50":times[60],"frame_p95":times[114],"gpu_p50":gpu[60],"render_cpu_p50":cpu[60],"scopes":hud.stats_overlay.cpu_details.duplicate(true)}
 results.append(row);print("PERFORMANCE_DETAIL ",JSON.stringify(row))
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false
 hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 # Test-only isolation from keyboard/mouse input in another task.
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false)
 get_tree().root.gui_disable_input=true
 hud.stats_overlay.set_held(true)
 await measure("baseline_24_actors")
 if hud.stats_overlay.cpu_details.is_empty():push_error("Missing CPU scopes");get_tree().quit(1);return
 var text:String=hud.stats_overlay.report()
 if not text.contains("Models / pose") or not text.contains("GPU viewports"):push_error("Missing report detail");get_tree().quit(1);return
 var old_clipboard:=DisplayServer.clipboard_get()
 var event:=InputEventKey.new();event.keycode=KEY_C;event.ctrl_pressed=true;event.pressed=true
 hud.stats_overlay._input(event)
 await get_tree().process_frame
 var copied:=DisplayServer.clipboard_get()
 DisplayServer.clipboard_set(old_clipboard)
 if not copied.contains("CPU scopes") or not copied.contains("Visible draws / primitives / shadow draws"):
  push_error("F2 copy report failed");get_tree().quit(1);return
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://performance-detail.png")
 var grass=view.outdoor_view.get_node("Grass");grass.hide()
 await measure("grass_hidden");grass.show()
 var trees=view.outdoor_view.get_node("Trees");trees.hide()
 await measure("trees_hidden");trees.show()
 for actor in view.actors:actor.hide()
 await measure("actors_hidden")
 for actor in view.actors:actor.show()
 for actor in view.actors:actor.paused=true
 await measure("actors_animation_paused")
 for actor in view.actors:actor.paused=false
 var previous=hud.world.msaa_3d;hud.world.msaa_3d=Viewport.MSAA_2X
 await measure("MSAA_2x");hud.world.msaa_3d=previous
 await measure("baseline_repeat")
 var file:=FileAccess.open("user://performance-detail.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
 hud.stats_overlay.set_held(false)
 if preload("res://combat_profiler.gd").enabled:push_error("Profiling remained enabled");get_tree().quit(1);return
 print("PERFORMANCE_DETAIL_PASS report=",ProjectSettings.globalize_path("user://performance-detail.json")," viewport=",hud.world.size)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
