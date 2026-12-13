extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var light=app.preview.lighting
 var clouds=app.find_child("DaylightClouds",true,false)
 var reference=app.find_child("MeadowLighting",true,false)
 assert(clouds.editable and light.meadow_reference)
 var clear:float=light.sun.light_energy
 clouds.value=100
 assert(not light.meadow_reference and not reference.button_pressed)
 for i in 3:await process_frame
 assert(light.cloud_cover==1 and light.cloud_shadows.coverage==1 and light.cloud_shadows.materials.active)
 assert(light.world.environment==light.game_environment)
 clouds.value=0
 assert(light.cloud_cover==0 and is_equal_approx(light.sun.light_energy,clear))
 var revision:int=light.revision
 for i in 5:await process_frame
 assert(light.revision==revision)
 print("CLOUDINESS_CONTROL_PASS real slider, reference release, sun attenuation, clear restore, idle reuse")
 root.get_node("EvaluationShutdown").shutdown()
