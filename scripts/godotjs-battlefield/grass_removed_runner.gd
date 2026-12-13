extends "res://performance_detail_runner.gd"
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
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 hud.stats_overlay.set_held(true)
 await measure("grass_contacts_removed")
 for row in hud.stats_overlay.cpu_details:
  assert(not row.label.begins_with("Grass / contact") and row.label!="Actors / contact shapes","Grass contact work still active")
 var count:=0
 for chunk in view.outdoor_view.get_node("Grass").get_children():count+=chunk.multimesh.instance_count
 assert(count==721372,"Default grass density changed")
 assert(is_instance_valid(view.outdoor_view.mud_footprints))
 var snow=view.outdoor_view.snow_system
 while not snow.ready_field:await get_tree().process_frame
 snow.command("depth",1.)
 for i in 30:await get_tree().process_frame
 assert(not snow.gpu_trial.can_sleep(),"Snow no longer accumulates")
 assert(not view.actors[0].snow_contacts().is_empty(),"Snow contacts removed")
 for shader_name in ["grass_construction_card","grass_construction_blade","grass_construction_shell","fresh_grass","restored_cover"]:
  var node:=MeshInstance3D.new();node.mesh=PlaneMesh.new();var mat:=ShaderMaterial.new();mat.shader=load("res://"+shader_name+".gdshader");node.material_override=mat;node.position=view.actors[0].position+Vector3.UP;view.add_child(node)
  for i in 3:await get_tree().process_frame
  await RenderingServer.frame_post_draw
  node.queue_free()
 print("GRASS_REMOVAL_PASS no contact scopes, unchanged density, snow contacts and accumulation retained, shader variants rendered")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
