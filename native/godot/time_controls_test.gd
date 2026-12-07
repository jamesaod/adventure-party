extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var light=app.preview.lighting
 var fixed=app.find_child("MeadowLighting",true,false)
 assert(light.meadow_reference and fixed.button_pressed)
 var reference_energy=light.sun.light_energy
 var reference_rotation=light.sun.rotation_degrees
 var reference_ambient=light.world.environment.ambient_light_energy
 for hour in [12.25,0,18,6,12]:
  app.find_child("DaylightTime",true,false).set_value(hour)
  if hour==12:
   assert(is_equal_approx(light.sun.light_energy,reference_energy))
   assert(light.sun.rotation_degrees.is_equal_approx(reference_rotation))
   assert(is_equal_approx(light.world.environment.ambient_light_energy,reference_ambient))
   assert(light.sun.light_color==Color.WHITE)
  if hour==12.25:assert(light.sun.light_energy>reference_energy*0.99)
 for hour in [6,12,18,0]:
  app.find_child("TimePreset"+str(hour),true,false).pressed.emit()
  assert(is_equal_approx(light.hour,hour) and not light.meadow_reference and not fixed.button_pressed)
  assert(light.world.environment==light.game_environment)
  assert(app.find_child("TimeLabel",true,false).text=="TIME %02d:00"%hour)
 assert(light.sun.light_energy<0.001)
 fixed.button_pressed=true
 assert(light.meadow_reference and is_equal_approx(light.sun.light_energy,1.7))
 app.find_child("DaylightTime",true,false).value=14.25
 assert(not light.meadow_reference and is_equal_approx(light.hour,14.25))
 assert(app.find_child("TimeLabel",true,false).text=="TIME 14:15")
 assert(not app.preview.get_viewport().use_taa and light.world.environment.ssao_enabled)
 print("TIME_CONTROLS_PASS presets, night, reference restore, slider, disabled TAA, preserved AO")
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()
