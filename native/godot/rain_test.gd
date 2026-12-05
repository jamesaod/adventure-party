extends SceneTree
func _initialize():call_deferred("run")
func run():
 var state=preload("res://rain_state.gd").new()
 for row in JSON.parse_string(FileAccess.get_file_as_string("res://rain-reference.json")):
  for i in int(row.steps):state.step(0.25,row.rain)
  assert(abs(state.wet-row.wet)<0.000001 and abs(state.water-row.water)<0.000001,"Browser wetness parity")
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var outdoor=view.outdoor_view;var effects=outdoor.water_effects
 var trees=outdoor.get_node("Trees");var grass=outdoor.get_node("Grass");var blocked=outdoor.map_data.blocked.duplicate(true)
 var slider=app.find_children("WeatherRAIN","HSlider",true,false)[0]
 var overlay=app.find_children("RainOverlay","Control",true,false)[0]
 assert(overlay.view==view and overlay.size.x>100 and overlay.size.y>100)
 var rows=[]
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 for amount in [0,25,100,0,100]:
  slider.value=amount
  assert(outdoor.rain_intensity==amount/100.0 and effects.rain_intensity==amount/100.0)
  for i in 30:await process_frame
  var samples=[];var last=Time.get_ticks_usec()
  for i in 90:
   await process_frame;await RenderingServer.frame_post_draw
   var now=Time.get_ticks_usec();samples.append((now-last)/1000.0);last=now
  samples.sort();rows.append({"rain":amount,"median_ms":samples[45],"p95_ms":samples[85]})
  assert(effects.rings.size()<=96 and effects.drops.size()<=384)
  assert(outdoor.get_node("Trees")==trees and outdoor.get_node("Grass")==grass and outdoor.map_data.blocked==blocked)
 assert(effects.emissions>0)
 assert(overlay.audio_layers.size()==2 and overlay.audio_layers[0].playing)
 view.audio.set_enabled(false)
 for i in 30:overlay.update_audio(0.1)
 assert(not overlay.audio_layers[0].playing and not overlay.audio_layers[1].playing)
 view.audio.set_enabled(true)
 overlay.update_audio(0.1)
 assert(overlay.audio_layers[0].playing)
 for i in 1200:outdoor.rain_state.step(0.25,1)
 outdoor.rain_state.credit=1
 await process_frame;await RenderingServer.frame_post_draw
 assert(outdoor.rain_state.water>0.15)
 root.get_texture().get_image().save_png("res://../../.local/g066-rain.png")
 slider.value=0
 for i in 3:await process_frame
 assert(not overlay.visible)
 var previous=outdoor.rain_state.water
 for i in 400:outdoor.rain_state.step(0.25,0)
 assert(outdoor.rain_state.water<previous)
 app.show_setup();await process_frame;await process_frame
 assert(not is_instance_valid(effects) and not is_instance_valid(overlay))
 print("RAIN_PASS ",JSON.stringify(rows));quit()
