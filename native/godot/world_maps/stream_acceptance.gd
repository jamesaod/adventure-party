extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=load("res://world_maps/editor.tscn").instantiate();root.add_child(editor)
 var data=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/reference/stream-full-path-map.json"))
 editor.restore(data);editor.set_texture_style(0)
 editor.camera.size=18.;editor.camera.h_offset=-2.;editor.focus=Vector3(0,0,1.5);editor.aim()
 if OS.get_cmdline_user_args().has("--check"):
  while not editor.pending.is_empty() or editor.build_requested or editor.combat_grass.busy or editor.streams.busy:await process_frame
  assert(not editor.streams.recipe.is_empty());print("STREAM_ACCEPTANCE_LAUNCH_PASS");quit()
