extends SceneTree
const Walk=preload("res://walk_presentation.gd")
const R=preload("res://movement_rules.gd")
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var fixtures=JSON.parse_string(FileAccess.get_file_as_string("res://generated/walk-presentation-fixtures.json"))
 var unit={"id":"walk","height":1.0,"x":0,"y":0,"alive":true}
 for test in fixtures:
  var field={"radius":20,"blocked":[],"edges":[],"depths":{}}
  if test.wet:
   for cell in R.disk(Vector2i.ZERO,20):field.depths[R.key(cell)]=0.3
  var path:Array=[]
  for p in test.path:path.append(Vector2i(p[0],p[1]))
  var curves:=Walk.prepare(field,[unit],unit,path)
  for i in curves.size():
   for j in 4:assert(curves[i][j].distance_to(Vector2(test.curves[i].points[j][0],test.curves[i].points[j][1]))<0.000001)
   var a:=Walk.arc(curves[i]);assert(absf(a.length-test.curves[i].length)<0.000001)
   var fractions=[0,.2,.5,.9,1]
   for j in fractions.size():assert(absf(Walk.parameter(a,fractions[j])-test.curves[i].parameters[j])<0.000001)
 var surfaces=JSON.parse_string(FileAccess.get_file_as_string("res://generated/footstep-fixtures.json"))
 for test in surfaces:assert(preload("res://combat_audio.gd").footstep_surface(test.kind,test.wear,test.wetness,test.water,test.indoor,test.snow)==test.expected)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;var s=view.controller;var audio=view.audio
 # Inspect the real mixer signal, not just the presence of a playback call.
 var capture:=AudioEffectCapture.new();AudioServer.add_bus_effect(0,capture)
 audio.play("melee-hit","capture")
 for i in 12:await process_frame
 var samples:PackedVector2Array=capture.get_buffer(capture.get_frames_available());var peak:=0.0
 for sample in samples:peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
 if DisplayServer.get_name()!="headless":assert(peak>0.00001,"No audio reached the native mixer")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1);audio.stop_all()
 assert(audio.event("impact","duplicate",{"outcome":{"hit":true},"ranged":false}))
 var count=audio.played.size();assert(not audio.event("impact","duplicate",{"outcome":{"hit":true}}));assert(audio.played.size()==count)
 audio.set_enabled(false);audio.event("release","muted",{});assert(audio.voices.is_empty() and audio.scheduled.is_empty())
 audio.set_enabled(true);await process_frame;assert(audio.voices.is_empty())
 for i in 30:audio.play("melee-hit",str(i))
 assert(audio.voices.size()==12);audio.stop_all()
 var mover=s.state.units.filter(func(u):return u.team=="friendly")[0];s.selected_id=mover.id
 var actor=view.views[mover.id]
 s.field={"radius":20,"blocked":[],"edges":[],"depths":{}}
 for u in s.state.units:u.x=8;u.y=u.deployment_index+4
 mover.x=-4;mover.y=-4;mover.spent=0
 actor.position=view.grounded_position(R.world(Vector2i(mover.x,mover.y)))
 actor.rotation.y=PI;var initial_angle=actor.rotation.y
 var done:Array=[false]
 # Start asynchronous movement without awaiting to observe its facing mid-step.
 move_probe(view,Vector2i(-3,-4),done)
 await process_frame;await process_frame
 assert(absf(wrapf(actor.rotation.y-initial_angle,-PI,PI))<PI*0.5,"Facing snapped at departure")
 while not done[0]:await process_frame
 var first_clock:float=actor.walk_clock
 assert(first_clock>0.5)
 await view.move_selected(Vector2i(-2,-4))
 assert(actor.walk_clock>first_clock+0.5,"Walk cycle restarted between commands")
 var feet=audio.events.filter(func(e):return e.kind=="footstep")
 assert(not feet.is_empty(),"Production walking generated no foot plants")
 # Water selects the original water pool at a real wet map point.
 var wet_point:=Vector3.ZERO;var found:=false
 for x in range(-20,20):
  for z in range(-20,20):
   if preload("res://outdoor_field.gd").sample(x,z).y>0.002:wet_point=Vector3(x,0,z);found=true;break
  if found:break
 assert(found);actor.set_action("move");view.on_foot_plant(mover.id,wet_point)
 assert(audio.events[-1].kind=="footstep" and audio.events[-1].data.surface=="water")
 actor.set_action("idle")
 # Authored bow draw -> actual release -> flight -> impact -> completion.
 var target=s.state.units.filter(func(u):return u.team=="hostile")[0]
 target.x=mover.x+2;target.y=mover.y;target.hp=1000
 view.views[target.id].position=view.grounded_position(R.world(Vector2i(target.x,target.y)))
 s.selected_id=mover.id;mover.shots_remaining=2;mover.ammo=20
 await view.attack_selected(target.id)
 var token=str(s.action_token)
 var events=audio.events.filter(func(e):return e.id==token)
 assert(events.map(func(e):return e.kind)==["windup","roll","release","impact","complete"])
 var sounds=audio.played.filter(func(e):return e.id==token).map(func(e):return e.key)
 assert("bow-draw" in sounds and "bow-release" in sounds and "bow-flight" in sounds and ("bow-hit" in sounds or "bow-miss" in sounds or "bow-shield" in sounds))
 var weak=weakref(audio);app.show_setup();await process_frame;await process_frame
 assert(weak.get_ref()==null,"Encounter retained its audio owner")
 print("WALK_AUDIO_GATE_PASS: ",fixtures.size()," original curve/arc fixtures; smooth facing; retained gait; actual foot plants=",feet.size(),"; mixer peak=",peak,"; bow sequence; bounded voices; duplicate/mute/teardown")
 quit()
func noop() -> void:pass
func move_probe(view,cell:Vector2i,done:Array) -> void:
 await view.move_selected(cell);done[0]=true
