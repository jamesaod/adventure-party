extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var P=preload("res://corpse_placement.gd")
 var field={"id":"outdoor-field","radius":10,"blocked":{},"edges":{}}
 var rail_root:=P.to_source(Vector3(3,0,0))
 var rail_clear=func(a,b):return P.clear_path(field,1.8,a,b)
 assert(rail_clear.call(rail_root,rail_root))
 assert(not P.fits(rail_root,P.footprint([Vector3.ZERO,Vector3(0,0,.72),Vector3(.1,0,.7)],0),rail_clear))
 assert(P.fits(rail_root,P.footprint([Vector3.ZERO,Vector3(.6,0,.1),Vector3(.6,0,-.1)],0),rail_clear))
 assert(not P.clear_path({"radius":5,"blocked":{"1,0":true},"edges":{}},1.8,Vector2.ZERO,Vector2(64,0)))
 var cases=JSON.parse_string(FileAccess.get_file_as_string("res://generated/corpse-placement-fixtures.json"))
 for test in cases:
  var cursor:=[0]
  var random=func()->float:
   var value:float=test.values[cursor[0]];cursor[0]+=1;return value
  var valid=func(_a:Vector2,b:Vector2)->bool:return not test.blocked and (not test.half or b.x<=0)
  var others:Array=[]
  for other in test.others:others.append({"center":Vector2(other.center[0],other.center[1]),"radius":other.radius})
  var actual:Vector2=P.sample(Vector2.ZERO,1.8288,others,random,valid)
  assert(actual.distance_to(Vector2(test.expected.x,test.expected.y))<0.0001)
 var body={"shift":Vector2(35,0),"radius":24.}
 var old_body={"center":Vector2(35,0),"radius":24.}
 var clear=func(_a,_b):return true
 var avoid_living=func(root_position,_at,_radius):return root_position.x<=-24.
 var placement:Vector2=P.place(Vector2.ZERO,body,[old_body],func():return 0.,clear,avoid_living)
 assert(placement.x<=-24.,"Living-unit preference ignored")
 var separation:Vector2=placement+body.shift-old_body.center;separation.y/=P.SQUASH
 assert(separation.length()>=51.,"Final body footprint overlaps old corpse")
 var enclosed:Vector2=P.place(Vector2.ZERO,body,[old_body],func():return 0.,func(a,b):return a==b,avoid_living)
 assert(enclosed==Vector2.ZERO,"Blocked terrain crossed during fallback")
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var unit=view.controller.state.units[0];var actor=view.views[unit.id]
 var start:Vector3=actor.position;var cell:=Vector2i(unit.x,unit.y)
 var neighbor=view.views[view.controller.state.units[1].id];var neighbor_start:Vector3=neighbor.position
 unit.alive=false;view.begin_death(actor)
 var reservation=view.corpse_reservations.duplicate(true)
 view.begin_death(actor);assert(view.corpse_reservations==reservation)
 assert(actor.position.distance_to(start)<0.0001)
 var clip:Dictionary=actor.definition.assignments[actor.action_aliases.get("death","death")]
 var duration:float=(float(clip.end)-float(clip.start))/float(clip.get("speed",1.0))
 for fraction in [0.55,0.7,0.9,1.0]:
  actor.clock=duration*fraction;actor.sample()
  var endpoint:Vector3=actor.death_placement.end
  assert(Vector2(actor.position.x,actor.position.z).distance_to(Vector2(endpoint.x,endpoint.z))<0.0001,"Corpse slides during prone tail")
  var tilt:Quaternion=Quaternion.IDENTITY.slerp(actor.death_placement.get("tilt",Quaternion.IDENTITY),smoothstep(0.,1.,fraction))
  var expected:Quaternion=tilt*Quaternion(Vector3.UP,actor.death_placement.yaw+actor.death_placement.angle)
  assert(actor.quaternion.angle_to(expected)<0.001,"Corpse yaw continues during prone tail")
 actor.clock=100;actor.sample()
 assert(actor.position.distance_to(actor.death_placement.end)<0.0001)
 assert(Vector2i(unit.x,unit.y)==cell and neighbor.position==neighbor_start)
 assert(actor.action=="death" and neighbor.action!="death")
 # Reproduce a second unit dying on the first corpse's settled origin.
 neighbor.position=actor.position
 var neighbor_unit=view.controller.unit_by_id(str(neighbor.name));neighbor_unit.alive=false
 view.begin_death(neighbor)
 var a:Dictionary=view.corpse_reservations[actor.get_instance_id()]
 var b:Dictionary=view.corpse_reservations[neighbor.get_instance_id()]
 var gap:Vector2=a.center-b.center;gap.y/=P.SQUASH
 assert(gap.length()>=a.radius+b.radius+2.99,"Second corpse reused occupied settlement")
 # Exercise the real ranged-impact event, rather than merely testing vector negation.
 view.impact_event("blood-direction-check",{"damage":1,"target_id":unit.id},true,neighbor_unit.id,{"bone":-1,"point":actor.global_position+Vector3.UP},Vector3.RIGHT)
 assert(view.blood.emitter_axis(view.blood.bursts[-1]).dot(Vector3.LEFT)>.99,"Ranged blood did not spray toward source")
 var weak=weakref(actor);app.show_setup();await process_frame;await process_frame
 assert(weak.get_ref()==null)
 print("CORPSE_PLACEMENT_GATE_PASS: original fixtures; living preference; final-pose separation; repeated death on occupied spot; ranged entry spray; teardown")
 if root.has_node("EvaluationShutdown"):root.get_node("EvaluationShutdown").shutdown()
 else:quit()
