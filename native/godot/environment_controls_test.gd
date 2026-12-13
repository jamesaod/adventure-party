extends SceneTree
func _initialize():call_deferred("run")
func press(code:int,echo:bool=false):
 var key=InputEventKey.new();key.keycode=code;key.pressed=true;key.echo=echo;root.push_input(key,true)
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var menu=app.find_child("EnvironmentMenu",true,false)
 var hud=menu.get_parent()
 for title in ["STATS: ON","SOUND: ON","Ranged framing: ON","MSAA: 8x"]:
  var found=false
  for button in menu.find_children("*","Button",true,false):
   if button.text==title:found=true
  assert(found,title)
 var side=app.find_child("CombatSidebar",true,false)
 assert(side.find_children("*","Button",true,false).is_empty())
 press(KEY_BRACKETLEFT)
 assert(is_equal_approx(view.orbit_target,-PI/3.))
 var target=view.orbit_target
 press(KEY_BRACKETLEFT,true);assert(view.orbit_target==target)
 while view.orbit_tween.is_running():await process_frame
 press(KEY_BRACKETRIGHT);assert(is_equal_approx(view.orbit_target,PI/3.))
 while view.orbit_tween.is_running():await process_frame
 press(KEY_F3);assert(menu.visible)
 target=view.orbit_target;press(KEY_BRACKETLEFT);assert(view.orbit_target==target)
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://environment-controls.png")
 press(KEY_ESCAPE);assert(not menu.visible)
 print("ENVIRONMENT_CONTROLS_PASS settings moved, empty sidebar buttons, bracket rotation, repeat ignored, menu input isolation")
 root.get_node("EvaluationShutdown").shutdown()
