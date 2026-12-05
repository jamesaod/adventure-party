extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var outdoor=view.outdoor_view;var blocked=outdoor.map_data.blocked.duplicate(true)
 var slider=app.find_children("WeatherWIND","HSlider",true,false)[0]
 var rain=app.find_children("WeatherRAIN","HSlider",true,false)[0]
 var overlay=app.find_children("RainOverlay","Control",true,false)[0]
 slider.value=100
 for i in 10:await process_frame
 assert(outdoor.wind_intensity==1 and overlay.wind==1 and overlay.intensity==0 and overlay.visible)
 assert(overlay.wind_audio.size()==3 and overlay.wind_audio[0].playing)
 for mode in 6:
  outdoor.set_grass_construction(mode)
  var grass=outdoor.get_node("Grass")
  for value in [0,50,100]:
   slider.value=value
   for i in 3:await process_frame
   assert(outdoor.wind_intensity==value/100.0 and outdoor.get_node("Grass")==grass)
  await RenderingServer.frame_post_draw
 for season in ["Fall","Winter","Summer"]:
  assert(outdoor.set_season(season))
  for tree in outdoor.get_node("Trees").get_children():
   for mesh in tree.find_children("*","MeshInstance3D",true,false):
    assert(float(mesh.get_instance_shader_parameter("wind_height"))>0)
    for surface in mesh.mesh.get_surface_count():assert(mesh.get_surface_override_material(surface) is ShaderMaterial)
  for i in 3:await process_frame
  await RenderingServer.frame_post_draw
 assert(outdoor.map_data.blocked==blocked)
 var timings=[]
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 for value in [0,100,0]:
  slider.value=value
  for i in 20:await process_frame
  var samples=[];var last=Time.get_ticks_usec()
  for i in 60:
   await process_frame;await RenderingServer.frame_post_draw
   var now=Time.get_ticks_usec();samples.append((now-last)/1000.0);last=now
  samples.sort();timings.append({"wind":value,"median_ms":samples[30],"p95_ms":samples[57]})
 print("WIND_TIMINGS ",JSON.stringify(timings))
 slider.value=100
 rain.value=100
 for i in 30:await process_frame
 assert(overlay.audio_layers[0].playing and overlay.wind_audio[0].playing)
 root.get_texture().get_image().save_png("res://../../.local/g067-wind.png")
 view.audio.set_enabled(false)
 for i in 40:overlay.update_audio(0.1)
 for player in overlay.wind_audio+overlay.audio_layers:assert(not player.playing)
 slider.value=0;rain.value=0
 for i in 3:await process_frame
 assert(not overlay.visible and outdoor.wind_intensity==0)
 app.show_setup();await process_frame;await process_frame
 assert(not is_instance_valid(overlay))
 print("WIND_PASS all six grass modes, three seasons, wind-only, rain combination, mute, cleanup");quit()
