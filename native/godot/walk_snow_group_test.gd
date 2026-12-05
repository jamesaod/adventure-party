extends SceneTree
const W=preload("res://walk_presentation.gd")
const R=preload("res://movement_rules.gd")
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():push_error("WALK_LIVE_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var s=v.controller
 var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");snow.command("depth",2.);snow.paused=true
 await create_timer(.5).timeout
 v.combat_camera.manual();v.camera.size=8.;v.camera.position=R.world(Vector2i(-2,-4))+Vector3(0,10,10);v.camera.look_at(R.world(Vector2i(-2,-4)))
 var phases:Dictionary={}
 for actor in v.views.values():
  actor.paused=true;actor.set_action("move");phases[str(snappedf(actor.clock,.0001))]=true
  var saved:float=actor.clock;actor.set_action("idle");actor.set_action("move")
  assert(is_equal_approx(saved,actor.clock),"Walk phase restarted")
  actor.set_action("idle");actor.paused=false
 assert(phases.size()>1,"Actors still share gait phase")
 print("GAIT_VARIATION_PASS distinct=",phases.size())
 var chosen=[s.state.units.filter(func(u):return u.team=="friendly")[0],s.state.units.filter(func(u):return u.team=="hostile")[0]]
 for mover in chosen:
  for i in s.state.units.size():s.state.units[i].x=10;s.state.units[i].y=i
  mover.x=-5;mover.y=-4;mover.spent=0;mover.move=12;s.selected_id=mover.id
  s.field={"radius":30,"blocked":[],"edges":[],"depths":{}}
  var path=[Vector2i(-5,-4),Vector2i(-4,-4),Vector2i(-3,-4),Vector2i(-2,-4),Vector2i(-1,-4),Vector2i(0,-4)]
  var actor=v.views[mover.id];actor.position=v.grounded_position(R.world(path[0]));actor.rotation.y=PI
  var points:Array=[]
  var listener=func(kind,id,_data):
   if kind=="step":points.append(actor.position)
  v.combat_event.connect(listener)
  await process_frame
  await process_frame
  var done=[false];walk(v,path,done)
  var first_sample:=true
  var previous:Vector3=actor.position;var yaw:float=actor.rotation.y;var previous_time:=Time.get_ticks_usec()
  while not done[0]:
   await process_frame
   var now:=Time.get_ticks_usec();var dt:float=(now-previous_time)/1000000.0
   var delta:Vector3=actor.position-previous;delta.y=0
   assert(delta.length()<maxf(0.2,dt*4.0),"Position jumped at checkpoint")
   var change:=absf(wrapf(actor.rotation.y-yaw,-PI,PI))
   # Tween runs after process_frame: the first observation includes the prior frame.
   if not first_sample:assert(change<maxf(0.25,maxf(dt,v.get_process_delta_time())*PI*4),"Heading snapped change="+str(change)+" dt="+str(dt)+" process="+str(v.get_process_delta_time()))
   first_sample=false
   previous=actor.position;yaw=actor.rotation.y;previous_time=now
  v.combat_event.disconnect(listener)
  assert(points.size()==5,"Route failed to complete")
  assert(W.from_world(points[2]).distance_to(Vector2(path[3]))>0.001,"Actor retraced centerline")
  assert(Vector2i(mover.x,mover.y)==path[-1],"Tactical endpoint changed")
  print("WALK_LIVE_CORNER_PASS ",mover.id," checkpoints=",points.size())
 v.outdoor_view.get_node("Trees").visible=false
 v.combat_camera.set_process(false);v.combat_camera.manual();v.camera.size=7.
 var center:Vector3=(R.world(Vector2i(-5,-4))+R.world(Vector2i(0,-4)))*.5
 v.camera.position=center+Vector3(0,10,10);v.camera.look_at(center)
 await create_timer(.4).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://group-wandering-tracks.png")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
func walk(v,path,done):
 await v.move_selected(path[-1],path);done[0]=true
