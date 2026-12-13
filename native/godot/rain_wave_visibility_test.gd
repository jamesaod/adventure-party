extends SceneTree
func _initialize():call_deferred("run")
func frame():
 await process_frame
 await RenderingServer.frame_post_draw
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var view=app.preview
 var effects=view.outdoor_view.water_effects
 var waves=effects.circular_waves
 var water=view.outdoor_view.get_node("Water").material_override
 water.set_shader_parameter("flow_speed",0.)
 water.set_shader_parameter("fringe_strength",0.)
 for i in 90:await frame()
 paused=true
 for tween in get_processed_tweens():tween.kill()
 waves.events.clear();effects.rain_intensity=1.
 for i in 15:effects._process(.1);waves._process(.1)
 assert(waves.events.size()>=10)
 var snapshot=waves.events.duplicate(true)
 for event in snapshot:assert(view.camera.is_position_in_frustum(Vector3(event.p.x,0.,event.p.y)))
 await frame();await frame();await frame()
 var on=view.get_viewport().get_texture().get_image()
 waves.events.clear();waves.sync()
 await frame();await frame();await frame()
 var off=view.get_viewport().get_texture().get_image()
 var changed:=0
 var centers:Array[Vector2]=[]
 for event in snapshot:centers.append(view.camera.unproject_position(Vector3(event.p.x,0.,event.p.y)))
 for y in on.get_height():
  for x in on.get_width():
   var near_wave:=false
   for center in centers:
    if center.distance_squared_to(Vector2(x,y))<1600.:near_wave=true;break
   if not near_wave:continue
   var a=on.get_pixel(x,y);var b=off.get_pixel(x,y)
   if maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>3./255.:changed+=1
 on.save_png("user://rain-waves-normal-zoom.png")
 assert(changed>100,"Rain waves not readable at normal combat zoom")
 print("RAIN_NORMAL_ZOOM_PASS pixels=",changed," waves=",snapshot.size()," camera_size=",view.camera.size)
 paused=false
 root.get_node("EvaluationShutdown").shutdown()
