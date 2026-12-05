extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");snow.command("depth",1.);snow.intensity=1.
 v.combat_camera.manual();v.camera.size=12.
 for style in [2,4,5]:
  snow.set_snowfall_style(style)
  await create_timer(2.).timeout
  assert(snow.heavy_snow.visible==(style>=4))
  var frames:Array=[]
  for i in 60:
   var start:=Time.get_ticks_usec();await process_frame;frames.append((Time.get_ticks_usec()-start)/1000.)
  frames.sort();print("SNOW_STYLE_FRAME_MS ",style," median=",frames[30]," p95=",frames[57])
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://heavy-snow-"+str(style)+".png")
 for zoom in [3.,17.]:
  v.camera.size=zoom;await create_timer(.5).timeout;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://heavy-snow-zoom-"+str(zoom)+".png")
 v.lighting.set_meadow_reference(false);v.lighting.set_conditions(0.,0.,"Winter")
 await create_timer(.5).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://heavy-snow-night.png")
 snow.paused=true;await process_frame
 var clock:float=snow.heavy_snow.clock;await create_timer(.25).timeout;assert(snow.heavy_snow.clock==clock)
 snow.show_flakes=false;await process_frame;await process_frame;assert(not snow.heavy_snow.visible);assert(not v.lighting.world.environment.fog_enabled)
 snow.show_flakes=true;snow.paused=false;snow.intensity=0.;await process_frame;await process_frame;assert(not snow.heavy_snow.visible)
 print("HEAVY_SNOW_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
