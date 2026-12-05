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
 v.begin_death(actor)
 while not actor.settled_death:await process_frame
 await create_timer(.5).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://baseline-close-body.png")
 for zoom in [5.,12.]:
  v.camera.size=zoom;await create_timer(.2).timeout;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://baseline-zoom-"+str(zoom)+".png")
 print("BASELINE_VISUAL_CAPTURE_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
