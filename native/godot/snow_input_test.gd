extends SceneTree
func _initialize():call_deferred("run")
func click(control:Control,fraction:float=0.5):
 var point:=control.get_global_rect().position+Vector2(control.size.x*fraction,control.size.y*0.5)
 var motion:=InputEventMouseMotion.new();motion.position=point;root.push_input(motion)
 for down in [true,false]:
  var event:=InputEventMouseButton.new();event.position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
  root.push_input(event);await process_frame
func run():
 var start:=Time.get_ticks_usec()
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var snow=view.outdoor_view.snow_system
 var deadline:=Time.get_ticks_msec()+120000
 while not snow.ready_field and Time.get_ticks_msec()<deadline:await process_frame
 assert(snow.ready_field)
 await process_frame
 var scroll=app.find_child("EnvironmentScroll",true,false)
 var add=app.find_child("SnowAdd",true,false)
 scroll.ensure_control_visible(add)
 await process_frame;await process_frame
 var before:=Time.get_ticks_usec();await click(add)
 assert(snow.depth_offset==0.5,"Mouse click did not apply +3 inches")
 var click_ms:float=(Time.get_ticks_usec()-before)/1000.0
 var slider=app.find_child("WeatherSNOW",true,false)
 scroll.ensure_control_visible(slider)
 await process_frame;await process_frame
 await click(slider,0.8)
 assert(snow.intensity>0.5,"Actual slider mouse input was blocked")
 slider.value=100
 while not snow.busy:await process_frame
 scroll.ensure_control_visible(add);await process_frame;await process_frame
 var active_start:=Time.get_ticks_usec();await click(add)
 assert(snow.depth_offset==1.0,"Active snowfall blocked the add button")
 var active_ms:float=(Time.get_ticks_usec()-active_start)/1000.0
 scroll.ensure_control_visible(slider);await process_frame;await process_frame
 await click(slider,0.3);assert(snow.intensity<0.5,"Active snowfall blocked slider input")
 print("SNOW_ACTIVE_MOUSE_PASS click_to_frames_ms=",active_ms)
 print("SNOW_REAL_INPUT_PASS cached=",snow.setup_cached," setup_ms=",snow.setup_ms," encounter_ms=",(Time.get_ticks_usec()-start)/1000.0," click_to_frames_ms=",click_ms," intensity=",snow.intensity)
 snow.intensity=0;snow.paused=true
 app.show_setup();await process_frame;quit()
