extends SceneTree
func _initialize():call_deferred("run")
func capture(name:String):
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://compact-"+name+".png")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 await capture("title")
 var panel=app.screen.find_child("MenuPanel",true,false)
 assert(panel.size.x<=602 and panel.size.y<=392)
 app.show_setup();await capture("setup")
 panel=app.screen.find_child("MenuPanel",true,false)
 assert(panel.size.x<=822 and panel.size.y<=592)
 assert(not app.start_button.disabled and app.row_controls.size()==app.draft.groups.size())
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var menu=app.find_child("EnvironmentMenu",true,false);var hud=menu.get_parent()
 assert(hud.world.msaa_3d==Viewport.MSAA_8X and not hud.world.use_taa)
 hud.toggle_environment()
 var tabs=menu.find_child("EnvironmentTabs",true,false)
 var glass=menu.find_child("EnvironmentPanel",true,false)
 assert(glass.get_theme_stylebox("panel").bg_color.a<.8)
 for index in 4:
  tabs.current_tab=index;await capture("environment-"+str(index))
  assert(glass.size.x<=306 and glass.size.y<=382)
  assert(glass.position.x+glass.size.x<=hud.battlefield_area.global_position.x+hud.battlefield_area.size.x)
 tabs.current_tab=0
 root.size=Vector2i(1024,640);await capture("small")
 assert(glass.get_global_rect().end.x<=hud.size.x and glass.get_global_rect().end.y<=hud.size.y)
 print("COMPACT_MENUS_PASS title/setup bounds, four tabs, translucency, viewport bounds, 8x default")
 root.get_node("EvaluationShutdown").shutdown()
