extends Node
var view
var material:ShaderMaterial
var original:Shader
var optimized:Shader
var results:Array=[]
var captures:Dictionary={}
func _ready():call_deferred("run")
func sample(label:String,shader:Shader,capture:bool=true)->void:
 material.shader=shader
 for i in 90:await get_tree().process_frame
 var times:Array=[];var cpu:Array=[]
 for i in 120:
  await get_tree().process_frame
  times.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport().get_viewport_rid()))
  cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport().get_viewport_rid()))
 times.sort();cpu.sort()
 var row:Dictionary={"label":label,"gpu_p50":times[60],"gpu_p95":times[114],"render_cpu_p50":cpu[60]};results.append(row);print("GRASS_GPU ",JSON.stringify(row))
 if capture:
  await RenderingServer.frame_post_draw
  var picture:Image=view.get_viewport().get_texture().get_image()
  picture.convert(Image.FORMAT_RGBA8)
  picture.save_png("user://grass-gpu-"+label+".png")
  captures[label]=picture.get_data()
  if "optimized" in label:
   var reference:String=label.replace("optimized","original")
   var a:PackedByteArray=captures[reference];var b:PackedByteArray=captures[label]
   var changed:=0;var total:=0;var largest:=0
   for i in a.size():
    var delta:=absi(int(a[i])-int(b[i]));total+=delta;largest=maxi(largest,delta)
    if delta>0:changed+=1
   print("GRASS_GPU_IMAGE ",JSON.stringify({"label":label,"changed_channels":changed,"mean_channel_delta":float(total)/a.size(),"max_delta":largest}))
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false
 var hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 while view.outdoor_view.snow_system.gpu_trial==null or not view.outdoor_view.snow_system.gpu_trial.ready or view.outdoor_view.snow_system.gpu_trial.busy:await get_tree().process_frame
 Engine.time_scale=0.0
 view.process_mode=Node.PROCESS_MODE_DISABLED
 var grass=view.outdoor_view.get_node("Grass")
 material=grass.get_child(0).multimesh.mesh.surface_get_material(0)
 original=Shader.new();original.code=FileAccess.get_file_as_string("res://outdoor_grass_24_100_reference.gdshader").replace("TIME","8.0")
 optimized=Shader.new();optimized.code=FileAccess.get_file_as_string("res://outdoor_grass.gdshader").replace("TIME","8.0")
 RenderingServer.viewport_set_measure_render_time(view.get_viewport().get_viewport_rid(),true)
 var count:=0
 for node in grass.get_children():
  if node is MultiMeshInstance3D:count+=node.multimesh.instance_count
 print("GRASS_GPU_INSTANCES ",count," viewport=",view.get_viewport().size)
 await sample("original",original)
 await sample("optimized",optimized)
 await sample("original_repeat",original,false)
 var mask=view.outdoor_view.grass_contacts
 mask.image.fill(Color(.25,.65,.9,.6));mask.texture.set_image(mask.image);RenderingServer.global_shader_parameter_set("grass_contact_region",Vector4(0,0,1,1))
 await sample("trails_original",original)
 await sample("trails_optimized",optimized)
 mask.image.fill(Color(1.,.65,.9,.6));mask.texture.update(mask.image)
 await sample("flattened_original",original)
 await sample("flattened_optimized",optimized)
 mask.image.fill(Color(.25,.65,.9,.6));mask.texture.update(mask.image)
 var snow=view.outdoor_view.snow_system
 var owner=snow.gpu_trial
 if owner==null or not owner.gpu.known_empty:push_error("Expected empty baseline snow");get_tree().quit(1);return
 while owner.busy:await get_tree().process_frame
 owner.submit(0.,[{"type":"depth","value":.5,"trees":snow.tree_shelters()}],[],snow.tree_shelters(),0.)
 while owner.busy:await get_tree().process_frame
 if owner.gpu.known_empty:push_error("Snow fast path stayed enabled after depth addition");get_tree().quit(1);return
 await sample("snow_trails_original",original)
 await sample("snow_trails_optimized",optimized)
 while owner.busy:await get_tree().process_frame
 owner.submit(0.,[{"type":"melt","value":Vector4(0.,0.,1.,1.)}],[],snow.tree_shelters(),0.)
 while owner.busy:await get_tree().process_frame
 if owner.gpu.known_empty:push_error("Partial melt incorrectly enabled fast path");get_tree().quit(1);return
 owner.submit(0.,[{"type":"clear","value":null}],[],snow.tree_shelters(),0.)
 while owner.busy:await get_tree().process_frame
 if not owner.gpu.known_empty:push_error("Clear did not restore empty state");get_tree().quit(1);return
 owner.submit(.001,[],[],snow.tree_shelters(),0.)
 while owner.busy:await get_tree().process_frame
 if owner.gpu.known_empty:push_error("Snowfall did not disable fast path");get_tree().quit(1);return
 print("GRASS_SNOW_STATE_PASS initial empty / added depth / partial melt / full clear / renewed snowfall")
 var file:=FileAccess.open("user://grass-gpu-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
 print("GRASS_GPU_PASS")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
