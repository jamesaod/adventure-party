extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var start: Vector3=view.camera.position
 view.rotate_view(1)
 var pivot: Vector3=view.orbit_pivot
 var actor=view.views.values()[0];actor.set_action("move")
 var movement=view.create_tween();movement.tween_property(actor,"position",actor.position+Vector3(1,0,0),0.4)
 var position: Vector3=actor.position
 var frames:=0;var begin:=Time.get_ticks_usec();var previous:=begin;var worst:=0
 while view.orbit_tween.is_running():
  await process_frame
  var now:=Time.get_ticks_usec();worst=maxi(worst,now-previous);previous=now;frames+=1
 assert(frames>2,"Rotation did not span frames")
 assert(actor.position.distance_to(position)>0.9,"Movement stopped during rotation")
 assert(view.camera.position.distance_to(pivot+(start-pivot).rotated(Vector3.UP,PI/3))<0.001)
 view.rotate_view(-1);view.rotate_view(-1);view.rotate_view(1)
 while view.orbit_tween.is_running():await process_frame
 assert(view.camera.position.distance_to(start)<0.001,"Rapid clicks lost their requested steps")
 view.rotate_view(1);await process_frame;view.stop_rotation()
 var stopped: Vector3=view.camera.position
 for i in 5:await process_frame
 assert(view.camera.position.distance_to(stopped)<0.001)
 view.rotate_view(1);app.show_setup();await process_frame;await process_frame
 print("ROTATION_GATE_PASS: live movement, final angle, rapid reversal, pan cancellation, teardown; frames=",frames," max interval ms=",worst/1000.0)
 quit()
