extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");v.outdoor_view.get_node("Trees").visible=false;snow.command("depth",2.)
 await create_timer(.5).timeout
 var actor:Node3D=v.views.values()[0]
 actor.position=Vector3(-10,preload("res://outdoor_field.gd").elevation(-10,0),0)
 v.combat_camera.manual();v.camera.size=3.5;v.camera.position=Vector3(-9,5,5);v.camera.look_at(Vector3(-9,0,0))
 actor.set_action("move")
 var start:=Time.get_ticks_msec()
 while Time.get_ticks_msec()-start<3500:
  var t:float=float(Time.get_ticks_msec()-start)/3500.
  actor.position.x=-10+t*2.;actor.position.z=sin(t*PI)*.5
  actor.position.y=preload("res://outdoor_field.gd").elevation(actor.position.x,actor.position.z)
  actor.rotation.y=atan2(2.,cos(t*PI)*.5*PI)
  await process_frame
 actor.set_action("idle");await create_timer(.4).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://baseline-close-tracks.png")
 # Remove every grass mesh: the snow detail must remain.
 v.outdoor_view.get_node("Grass").visible=false
 for inches in [0.,0.5,2.,6.,12.]:
  snow.command("clear");snow.command("depth",inches/6.)
  await create_timer(.35).timeout
  for zoom in [3.5,8.,20.]:
   v.camera.size=zoom
   await create_timer(.2).timeout;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://snow-detail-"+str(inches)+"-"+str(zoom)+".png")
 v.camera.size=3.5
 var comparisons:Array[Image]=[]
 for enabled in [0.,1.]:
  v.outdoor_view.ground_material.set_shader_parameter("snow_surface_detail",enabled)
  await create_timer(.4).timeout;await RenderingServer.frame_post_draw
  var shot:Image=root.get_texture().get_image();comparisons.append(shot)
  shot.save_png("user://snow-texture-toggle-"+str(enabled)+".png")
 var difference:=0.;var changed:=0
 for y in range(170,350):
  for x in range(80,340):
   var a:Color=comparisons[0].get_pixel(x,y);var b:Color=comparisons[1].get_pixel(x,y)
   var d:=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b);difference+=d/3.
   if d>.001:changed+=1
 difference/=46800.
 assert(changed>100,"Dedicated texture disappeared with grass hidden")
 assert(difference<.03,"Snow texture is no longer subtle")
 print("SNOW_DETAIL_AB_PASS grass_hidden changed_pixels=",changed," mean_difference=",difference)
 snow.command("clear");snow.command("depth",2.);await create_timer(.35).timeout
 # Restamp through the original contact path after the depth sweep.
 snow.gpu_trial.previous.clear()
 actor.set_action("move");var second_start:=Time.get_ticks_msec()
 while Time.get_ticks_msec()-second_start<2500:
  actor.position.x=-10+float(Time.get_ticks_msec()-second_start)*.0008
  actor.position.z=0.;actor.position.y=preload("res://outdoor_field.gd").elevation(actor.position.x,0.)
  await process_frame
 actor.set_action("idle");v.camera.size=3.5
 v.begin_death(actor)
 while not actor.settled_death:await process_frame
 await create_timer(.5).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://snow-detail-body.png")
 for zoom in [5.,12.]:
  v.camera.size=zoom;await create_timer(.2).timeout;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://baseline-zoom-"+str(zoom)+".png")
 print("SNOW_DETAIL_VISUAL_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
