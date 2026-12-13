extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=load("res://world_maps/editor.tscn").instantiate();root.add_child(editor)
 editor.restore(JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/reference/stream-approved-baseline-map.json")))
 editor.set_texture_style(3)
 editor.camera.size=7.;editor.camera.h_offset=-2.;editor.focus=Vector3(-3.5,0,1.8);editor.aim()
 DisplayServer.window_set_title("Native Hex Terrain - Meshy Grass Trial")
 if OS.get_cmdline_user_args().has("--check"):
  while not editor.pending.is_empty() or editor.build_requested or editor.combat_grass.busy or editor.streams.busy:await process_frame
  assert(editor.texture_style==3 and editor.material.get_shader_parameter("grass_pbr_enabled"))
  assert(editor.streams.bed.material_override.get_shader_parameter("grass_pbr_enabled"))
  print("MESHY_TRIAL_LAUNCH_PASS");quit()
