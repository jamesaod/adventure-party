extends SceneTree
var app
var view
var clouds
var rows=[]
var force_bake=false
func pipelines():
 var result=[]
 for monitor in [Performance.PIPELINE_COMPILATIONS_CANVAS,Performance.PIPELINE_COMPILATIONS_MESH,Performance.PIPELINE_COMPILATIONS_SURFACE,Performance.PIPELINE_COMPILATIONS_DRAW,Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:result.append(Performance.get_monitor(monitor))
 return result
func _initialize():call_deferred("run")
func sample(label:String,seconds:float):
 var frames=[];var gpu=[];var cpu=[];var setup=[];var process=[]
 var pipeline_start=pipelines()
 var start=Time.get_ticks_usec();var previous=start;var last_report=start
 var bakes=clouds.bake_count;var conversions=clouds.materials.conversions
 while Time.get_ticks_usec()-start<seconds*1000000.:
  if force_bake:clouds.rebuild(view.lighting.sun.global_basis.z.normalized())
  await process_frame
  var now=Time.get_ticks_usec();frames.append((now-previous)/1000.);previous=now
  gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport().get_viewport_rid()))
  cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport().get_viewport_rid()))
  setup.append(RenderingServer.get_frame_setup_time_cpu())
  process.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.)
  if now-last_report>2000000:
   print("CLOUD_PROGRESS ",label," elapsed=",(now-start)/1000000.," frame=",frames[-1]," pending=",clouds.materials.pending.size()," shaders=",clouds.materials.shaders.size()," bakes=",clouds.bake_count);last_report=now
 frames.sort();gpu.sort();cpu.sort();setup.sort();process.sort()
 var row={"stage":label,"frames":frames.size(),"median_ms":frames[frames.size()/2],"p95_ms":frames[int((frames.size()-1)*.95)],"max_ms":frames[-1],"gpu_ms":gpu[gpu.size()/2],"render_cpu_ms":cpu[cpu.size()/2],"setup_ms":setup[setup.size()/2],"process_ms":process[process.size()/2],"bakes":clouds.bake_count-bakes,"conversions":clouds.materials.conversions-conversions,"pending":clouds.materials.pending.size(),"shader_variants":clouds.materials.shaders.size()}
 var pipeline_end=pipelines()
 for i in pipeline_end.size():pipeline_end[i]-=pipeline_start[i]
 row["pipeline_compilations_canvas_mesh_surface_draw_specialization"]=pipeline_end
 row["raw_map_gpu_last_ms"]=RenderingServer.viewport_get_measured_render_time_gpu(clouds.viewport.get_viewport_rid())
 rows.append(row);print("CLOUD_PROFILE ",JSON.stringify(row))
 var f=FileAccess.open("user://cloud-performance.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"  "));f.close()
func run():
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 view=app.preview;view.ai.enabled=false;clouds=view.lighting.cloud_shadows
 RenderingServer.viewport_set_measure_render_time(view.get_viewport().get_viewport_rid(),true)
 RenderingServer.viewport_set_measure_render_time(clouds.viewport.get_viewport_rid(),true)
 RenderingServer.viewport_set_measure_render_time(clouds.viewport.get_viewport_rid(),true)
 app.find_child("WeatherWIND",true,false).value=0.
 app.find_child("DaylightClouds",true,false).value=0.
 await sample("clear_initial",4.)
 app.find_child("DaylightClouds",true,false).value=50.
 await sample("cloud_first_activation",4.)
 await sample("cloud_settled",4.)
 force_bake=true
 await sample("forced_map_rebake_every_frame_stress",4.)
 force_bake=false
 clouds.set_process(false);clouds.materials.set_process(false)
 RenderingServer.global_shader_parameter_set("combat_cloud_enabled",false)
 await sample("same_materials_cloud_sampling_disabled",4.)
 RenderingServer.global_shader_parameter_set("combat_cloud_enabled",true)
 view.outdoor_view.get_node("Grass").hide()
 await sample("clouds_without_grass",4.)
 view.outdoor_view.get_node("Grass").show()
 clouds.set_process(true);clouds.materials.set_process(true)
 app.find_child("DaylightClouds",true,false).value=0.
 await sample("original_materials_restored",4.)
 app.find_child("DaylightClouds",true,false).value=50.
 await sample("cloud_second_activation",4.)
 print("CLOUD_PROFILE_DONE")
 root.get_node("EvaluationShutdown").shutdown()
