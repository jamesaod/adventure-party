extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(150).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;v.combat_camera.manual()
 var fit=v.combat_camera.shadow_fit
 while not fit.initialized:await process_frame
 print("SHADOW_FIT_HEIGHTS ",fit.minimum_y," ",fit.maximum_y)
 var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");snow.command("depth",2.0);snow.paused=true
 await create_timer(.5).timeout
 var tree=v.outdoor_view.get_node("Trees").get_child(0)
 var target:Vector3=tree.global_position
 for zoom in [2.,7.,18.,30.]:
  v.camera.size=zoom;v.camera.position=target+Vector3(0,30,32);v.camera.look_at(target)
  for fitted in [false,true]:
   fit.enabled=fitted
   if not fitted:v.camera.near=.05;v.camera.far=100.
   for frame in 45:await process_frame
   var times:Array=[]
   for frame in 90:
    var start:=Time.get_ticks_usec();await process_frame;times.append((Time.get_ticks_usec()-start)/1000.)
   times.sort()
   print("SHADOW_FIT_TIMING ",zoom," ",fitted," actual_size=",v.camera.size," near/far=",v.camera.near,"/",v.camera.far," median=",times[45]," p95=",times[85])
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://shadow-fit-"+str(zoom)+"-"+str(fitted)+".png")
 # Sweep screen receivers while translating/rotating the camera. Every terrain
 # corner must remain in the fitted depth range, including maximum snow height.
 fit.enabled=true
 for yaw in [0.,1.,2.,3.,4.,5.]:
  target=tree.global_position+Vector3(sin(yaw)*20.,0,cos(yaw)*20.)
  for zoom in [2.,7.,18.,30.]:
   v.camera.size=zoom;v.camera.position=target+Vector3(0,30,32).rotated(Vector3.UP,yaw);v.camera.look_at(target)
   fit.update(v.camera)
   var size:Vector2=v.get_viewport().get_visible_rect().size
   for uv in [Vector2.ZERO,Vector2(1,0),Vector2.ONE,Vector2(0,1)]:
    var origin:Vector3=v.camera.project_ray_origin(uv*size);var direction:Vector3=v.camera.project_ray_normal(uv*size)
    for y in [fit.minimum_y,fit.maximum_y]:
     var pt:Vector3=origin+direction*((y-origin.y)/direction.y)
     var depth:float=(pt-v.camera.global_position).dot(-v.camera.global_basis.z)
     assert(depth<v.camera.far)
     if depth>0:assert(depth>v.camera.near)
 print("SHADOW_FIT_COVERAGE_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
