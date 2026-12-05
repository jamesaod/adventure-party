extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var P=preload("res://corpse_placement.gd")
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
 actor.clock=100;actor.sample()
 assert(actor.position.distance_to(actor.death_placement.end)<0.0001)
 assert(Vector2i(unit.x,unit.y)==cell and neighbor.position==neighbor_start)
 assert(actor.action=="death" and neighbor.action!="death")
 var weak=weakref(actor);app.show_setup();await process_frame;await process_frame
 assert(weak.get_ref()==null)
 print("CORPSE_PLACEMENT_GATE_PASS: 12 original fixtures; idempotent reservation; final pose; unchanged combat cell and neighbor; teardown")
 if root.has_node("EvaluationShutdown"):root.get_node("EvaluationShutdown").shutdown()
 else:quit()
