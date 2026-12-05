extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 for cycle in 2:
  app.launch_encounter();app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await process_frame
  app.preview.ai.enabled=false
  var snow=app.preview.outdoor_view.snow_system
  while not snow.ready_field:await process_frame
  app.find_child("WeatherSNOW",true,false).value=100
  var deadline:=Time.get_ticks_msec()+10000
  while not snow.busy and Time.get_ticks_msec()<deadline:await process_frame
  assert(snow.busy)
  var start:=Time.get_ticks_usec()
  app.show_setup();await process_frame;await process_frame
  assert(not is_instance_valid(snow))
  print("JS_CANCEL_PASS cycle=",cycle," ms=",(Time.get_ticks_usec()-start)/1000.0)
  for j in 30:await process_frame
 quit()
