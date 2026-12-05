extends Node
# Persistent across title, Workshop and battlefield; Escape retains game semantics.
var windowed_size:=Vector2i(1280,720)
var windowed_position:=Vector2i.ZERO
var previous_mode:=Window.MODE_WINDOWED
func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 var window:=get_tree().root
 windowed_size=window.size;windowed_position=window.position
 if not OS.has_feature("editor") and not OS.get_cmdline_user_args().has("--windowed"):toggle_fullscreen()
func is_fullscreen()->bool:
 return get_tree().root.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
func toggle_fullscreen():
 var window:=get_tree().root
 if is_fullscreen():
  window.mode=Window.MODE_WINDOWED
  window.size=windowed_size;window.position=windowed_position
  window.mode=previous_mode
 else:
  previous_mode=window.mode
  windowed_size=window.size;windowed_position=window.position
  window.mode=Window.MODE_FULLSCREEN
func _input(event:InputEvent):
 if event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_F11 or (event.keycode==KEY_ENTER and event.alt_pressed):
   toggle_fullscreen();get_viewport().set_input_as_handled()
