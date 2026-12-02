extends SceneTree
func _initialize():call_deferred("run")
func run():
 var model=preload("res://daylight.gd")
 var noon=model.evaluate(12,0,"Summer");var cloudy=model.evaluate(12,1,"Summer");var night=model.evaluate(0,0,"Summer")
 assert(noon.direct>cloudy.direct*10 and cloudy.diffuse>noon.diffuse)
 assert(night.direct==0 and night.diffuse<noon.diffuse*0.05)
 assert(model.evaluate(12,0,"Winter").elevation<noon.elevation)
 var twilight=model.evaluate(6,0,"Fall")
 assert(twilight.diffuse>night.diffuse)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 view.camera.size=16
 var light=view.lighting;var revision=light.revision
 light.set_conditions(11,0);assert(light.revision==revision)
 var time=app.find_child("DaylightTime",true,false);var clouds=app.find_child("DaylightClouds",true,false)
 assert(time!=null and clouds!=null and time.editable and clouds.editable)
 time.value=18;clouds.value=100
 assert(light.hour==18 and light.cloud_cover==1)
 for state in [[11.0,0.0,"Summer"],[12.0,1.0,"Summer"],[18.0,0.0,"Fall"],[0.0,0.0,"Winter"]]:
  light.set_conditions(state[0],state[1],state[2])
  for frame in 16:
   await process_frame
   if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
  assert(is_finite(light.sun.light_energy))
  if DisplayServer.get_name()!="headless":view.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../.local/daylight-%s-%s.png"%[state[0],state[1]]))
 revision=light.revision
 for frame in 10:await process_frame
 assert(light.revision==revision,"Static light rebuilt")
 app.show_setup();await process_frame;await process_frame
 assert(not is_instance_valid(light))
 print("DAYLIGHT_GATE_PASS: sun/cloud/season/twilight, live controls, idle reuse, GPU states and teardown")
 quit()
