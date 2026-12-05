extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;await process_frame
 var fixture=v.outdoor_view.branch_fork_prototype;assert(fixture!=null)
 v.outdoor_view.set_season("Winter")
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.05;v.camera.far=100.
 var target:Vector3=fixture.global_position+Vector3(0,1.,0)
 v.camera.global_position=target+Vector3(0,12,14);v.camera.look_at(target)
 for level in [0,1,2,3,4]:
  fixture.set_level(level);assert(fixture.cap.visible==(level>0))
  for zoom in [12.,5.]:
   v.camera.size=zoom;await create_timer(.5).timeout;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://branch-fork-"+str(level)+"-"+str(zoom)+".png")
 v.camera.size=12.
 for level in [0,4,0,4]:
  fixture.set_level(level);await create_timer(.25).timeout
  var frames:Array=[]
  for i in 60:
   var start:=Time.get_ticks_usec();await process_frame;frames.append((Time.get_ticks_usec()-start)/1000.)
  frames.sort();print("BRANCH_FORK_FRAME_MS ",level," median=",frames[30]," p95=",frames[57])
 print("BRANCH_FORK_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
