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
 var outlines=view.outlines
 await measure("dry_24_actors")
 for actor in view.actors:actor.paused=true;actor.hide()
 outlines.sync()
 for i in 5:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 assert(outlines.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED)
 assert(outlines.cover_viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED)
 assert(not outlines.composite.visible)
 var bytes:PackedByteArray=outlines.viewport.get_texture().get_image().get_data()
 for i in range(3,bytes.size(),4):assert(bytes[i]==0,"Stale silhouette survives sleep")
 await measure("empty_outlines_sleeping")
 # Reference empty passes: original continuously rendered viewports and composite.
 outlines.set_process(false);outlines.composite.show()
 outlines.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 outlines.cover_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await measure("empty_outlines_always_reference")
 outlines.set_process(true)
 for actor in view.actors:actor.show()
 outlines.sync()
 assert(outlines.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS and outlines.composite.visible)
 for i in 5:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var expected:PackedByteArray=outlines.viewport.get_texture().get_image().get_data()
 for actor in view.actors:actor.hide()
 outlines.sync()
 for i in 5:await get_tree().process_frame
 for actor in view.actors:actor.show()
 outlines.sync()
 for i in 5:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 assert(expected==outlines.viewport.get_texture().get_image().get_data(),"Wake changed silhouette pixels")
 # Falling bodies must keep the TAA cleanup mask awake, but settled deaths may sleep.
 for actor in view.actors:actor.hide()
 var actor=view.actors[0];actor.show();actor.set_action("death");actor.settled_death=false
 outlines.cleanup_falling=true;outlines.sync();assert(outlines.composite.visible)
 actor.settled_death=true;outlines.sync();assert(not outlines.composite.visible)
 outlines.cleanup_falling=false;actor.set_action("idle")
 for unit in view.actors:unit.show();unit.paused=false
 view.outdoor_view.set_rain(1.);hud.rain_overlay.intensity=1.
 await measure("rain_24_actors")
 view.outdoor_view.set_rain(0.);hud.rain_overlay.intensity=0.
 var snow=view.outdoor_view.snow_system
 while not snow.ready_field:await get_tree().process_frame
 snow.command("depth",2.);snow.intensity=1.
 await measure("snow_24_actors")
 snow.command("clear");snow.intensity=0.
 var grass=view.outdoor_view.get_node("Grass");grass.hide()
 await measure("grass_hidden_diagnostic");grass.show()
 await measure("dry_repeat")
 var file:=FileAccess.open("user://outline-performance-24-99.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
 print("OUTLINE_PERFORMANCE_PASS clear sleep wake exact-mask falling-cleanup report=",ProjectSettings.globalize_path("user://outline-performance-24-99.json"))
 get_tree().root.get_node("EvaluationShutdown").shutdown()
