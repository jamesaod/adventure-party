extends Node
const Profiler=preload("res://combat_profiler.gd")
var view
var hud
var results:Array=[]
var viewports:Array=[]
func _ready():call_deferred("run")
func collect(node:Node):
 if node is Viewport:
  viewports.append(node);RenderingServer.viewport_set_measure_render_time(node.get_viewport_rid(),true)
 for child in node.get_children():collect(child)
func gpu_sample(label:String)->Dictionary:
 for i in 25:await get_tree().process_frame
 var samples:Dictionary={}
 for i in 60:
  await get_tree().process_frame
  for viewport in viewports:
   var key:String=str(viewport.get_path())
   if not samples.has(key):samples[key]=[]
   samples[key].append(RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid()))
 var medians:Dictionary={}
 for key in samples:
  samples[key].sort();medians[key]=samples[key][30]
 var row:={"label":label,"gpu_viewports_ms":medians,"world_gpu_ms":medians[str(view.get_viewport().get_path())]}
 print("FEATURE_GPU ",JSON.stringify(row));return row
func toggle(feature:String,on:bool):
 match feature:
  "Grass":view.outdoor_view.get_node("Grass").visible=on
  "Trees":view.outdoor_view.get_node("Trees").visible=on
  "Units + equipment":
   for actor in view.actors:actor.visible=on
   view.outlines.sync()
  "Water + surface effects":view.outdoor_view.get_node("Water").visible=on
  "Sun shadows":view.lighting.sun.shadow_enabled=on
  "MSAA 8x":view.get_viewport().msaa_3d=Viewport.MSAA_8X if on else Viewport.MSAA_DISABLED
  "Cloud shading":view.lighting.cloud_shadows.materials.set_active(on)
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false;view.combat_camera.manual()
 print("FEATURE_INITIAL reference_lighting=",view.lighting.meadow_reference)
 view.lighting.set_meadow_reference(false)
 hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 collect(get_tree().root)
 var snow=view.outdoor_view.snow_system
 while not snow.ready_field:await get_tree().process_frame
 for condition in ["Normal","Rain","Snow","Cloudy"]:
  Engine.time_scale=1.;view.process_mode=Node.PROCESS_MODE_INHERIT
  snow.intensity=0.;snow.command("clear");view.outdoor_view.set_rain(0.);hud.rain_overlay.intensity=0.
  view.outdoor_view.rain_state.wet=0.;view.outdoor_view.rain_state.water=0.;view.outdoor_view.rain_state.credit=.25
  view.lighting.set_conditions(12.,0. if condition=="Normal" else 1.)
  if condition=="Rain":view.outdoor_view.set_rain(1.);hud.rain_overlay.intensity=1.
  if condition=="Snow":snow.command("depth",.5);snow.intensity=1.
  for i in view.actors.size():view.actors[i].clock=i*.137
  for i in 180:await get_tree().process_frame
  assert(view.lighting.cloud_shadows.materials.active==(condition!="Normal"),"Cloud activation mismatch")
  Profiler.reset(true)
  var sums:Dictionary={}
  for i in 240:
   await get_tree().process_frame
   for key in Profiler.current:
    sums[key]=sums.get(key,0.)+float(Profiler.current[key].ms)/240.
   Profiler.current.clear()
  Profiler.reset(false)
  var row:={"condition":condition,"cpu_scopes_ms":sums,"cloud_bakes":view.lighting.cloud_shadows.bake_count,"gpu":[]}
  print("FEATURE_CPU ",JSON.stringify(row))
  # Freeze the scene for paired GPU comparisons; only test toggles change.
  while snow.gpu_trial.busy:await get_tree().process_frame
  Engine.time_scale=0.;view.process_mode=Node.PROCESS_MODE_DISABLED
  row.gpu.append(await gpu_sample("baseline"))
  for feature in ["Grass","Trees","Units + equipment","Water + surface effects","Sun shadows","MSAA 8x","Cloud shading"]:
   if feature=="Cloud shading" and condition=="Normal":continue
   toggle(feature,false);row.gpu.append(await gpu_sample(feature+" off"));toggle(feature,true)
  row.gpu.append(await gpu_sample("baseline repeat"))
  results.append(row)
 var file:=FileAccess.open("user://feature-costs-24-102.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
 print("FEATURE_COST_PASS viewport=",view.get_viewport().size)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
