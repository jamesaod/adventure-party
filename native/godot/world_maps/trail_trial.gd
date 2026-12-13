extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=load("res://world_maps/editor.tscn").instantiate();root.add_child(editor)
 editor.ground_settings.load_values({})
 editor.set_texture_style(6)
 editor.show_editor_section(1)
 editor.fit_camera()
 DisplayServer.window_set_title("Native Hex Terrain - Grass Texture Field")
