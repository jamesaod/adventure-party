extends "res://grass_gpu_runner.gd"
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false;view.combat_camera.manual()
 var hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 Engine.time_scale=0.;view.process_mode=Node.PROCESS_MODE_DISABLED
 var grass=view.outdoor_view.get_node("Grass")
 material=grass.get_child(0).multimesh.mesh.surface_get_material(0)
 original=Shader.new();original.code=FileAccess.get_file_as_string("res://outdoor_grass_24_100_reference.gdshader").replace("TIME","8.0")
 RenderingServer.viewport_set_measure_render_time(view.get_viewport().get_viewport_rid(),true)
 var chunks:Dictionary={};var count:=0;var mesh:Mesh
 for node in grass.get_children():
  if not node is MultiMeshInstance3D:continue
  mesh=node.multimesh.mesh
  for i in node.multimesh.instance_count:
   var transform:Transform3D=node.multimesh.get_instance_transform(i)
   var key:=Vector2i(floori(transform.origin.x/8.),floori(transform.origin.z/8.))
   if not chunks.has(key):chunks[key]=[]
   chunks[key].append([transform,node.multimesh.get_instance_custom_data(i)]);count+=1
 var small:=Node3D.new();view.outdoor_view.add_child(small);small.hide()
 var copied:=0
 for key in chunks:
  var entries:Array=chunks[key];var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=entries.size()
  for i in entries.size():mm.set_instance_transform(i,entries[i][0]);mm.set_instance_custom_data(i,entries[i][1]);copied+=1
  var node:=MultiMeshInstance3D.new();node.multimesh=mm;node.extra_cull_margin=.8;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;small.add_child(node)
 assert(count==copied)
 # Production is now fine chunks; reconstruct coarse reference from identical data.
 var fine=grass;grass=small;small=fine
 print("GRASS_CHUNKS instances=",count," original=",grass.get_child_count()," small=",small.get_child_count())
 var position:Vector3=view.camera.position;var size:float=view.camera.size
 for variant in ["default","rotated","zoomed","tall_wind"]:
  if variant=="rotated":view.camera.position=position.rotated(Vector3.UP,PI/3);view.camera.look_at(Vector3.ZERO)
  if variant=="zoomed":view.camera.size=size*.6
  if variant=="tall_wind":material.set_shader_parameter("grass_height",2.);RenderingServer.global_shader_parameter_set("weather_wind",1.)
  grass.show();small.hide();await sample(variant+"_original",original)
  grass.hide();small.show();await sample(variant+"_optimized",original)
  grass.show();small.hide();await sample(variant+"_original_repeat",original,false)
 print("GRASS_CHUNK_PASS")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
