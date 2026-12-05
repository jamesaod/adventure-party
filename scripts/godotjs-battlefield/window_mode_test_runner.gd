extends Node
func _ready():
 var control=get_node("/root/WindowMode")
 var expected:=not OS.has_feature("editor") and not OS.get_cmdline_user_args().has("--windowed")
 if control.is_fullscreen()!=expected:fail("Startup mode");return
 if control.is_fullscreen():control.toggle_fullscreen()
 await get_tree().process_frame
 var window:=get_tree().root;window.size=Vector2i(1000,700)
 await get_tree().process_frame
 var size:=window.size;var position:=window.position
 var key:=InputEventKey.new();key.keycode=KEY_F11;key.pressed=true;window.push_input(key)
 await get_tree().process_frame
 if not control.is_fullscreen():fail("F11 enter");return
 key.echo=true;window.push_input(key)
 if not control.is_fullscreen():fail("Repeated key toggled");return
 key.echo=false;key.keycode=KEY_ENTER;key.alt_pressed=true;window.push_input(key)
 await get_tree().process_frame
 if control.is_fullscreen() or window.size!=size or window.position!=position:fail("Window restore");return
 print("WINDOW_MODE_PASS startup fullscreen=",expected,"; F11, Alt+Enter, repeat guard and window geometry restore")
 get_tree().quit()
func fail(reason:String):push_error(reason);get_tree().quit(1)
