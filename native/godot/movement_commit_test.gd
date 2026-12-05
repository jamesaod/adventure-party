extends SceneTree
const S=preload("res://combat_session.gd")
func session():
 var s=S.new()
 s.state={"phase":"combat-test","units":[{"id":"a","x":0,"y":0,"alive":true,"team":"friendly","move":6.0,"spent":0.0,"height":2.0,"full_move":false,"facing":0,"combat":{"intelligence":10}}]}
 s.selected_id="a"
 s.field={"radius":6,"blocked":[],"edges":[],"depths":{"0,0":1.2,"1,0":1.2,"2,0":1.2}}
 return s
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var s=session();var u=s.selected()
 var c=s.move_to(Vector2i(2,0))
 assert(c.path.size()==3 and u.x==0 and u.spent==0 and s.busy)
 assert(not s.finish_movement(c.token),"Early route completion accepted")
 assert(s.begin_movement_step(c.token,2).is_empty())
 assert(not s.begin_movement_step(c.token,1).is_empty())
 assert(u.x==0 and u.spent==0)
 assert(s.commit_movement_step(c.token,1))
 assert(u.x==1 and u.spent==2 and not u.full_move)
 assert(not s.commit_movement_step(c.token,1),"Duplicate cost charged")
 assert(not s.begin_movement_step(c.token,2).is_empty())
 assert(s.commit_movement_step(c.token,2) and u.x==2 and u.spent==4 and u.full_move)
 assert(s.finish_movement(c.token) and not s.busy)
 for failure in ["block","water","dead","budget","occupied"]:
  s=session();u=s.selected();c=s.move_to(Vector2i(2,0))
  s.begin_movement_step(c.token,1);assert(s.commit_movement_step(c.token,1))
  s.begin_movement_step(c.token,2)
  match failure:
   "block":s.field.blocked.append("2,0")
   "water":s.field.depths["2,0"]=2.1
   "dead":u.alive=false
   "budget":u.move=2.0
   "occupied":s.state.units.append({"id":"b","x":2,"y":0,"alive":true})
  assert(not s.commit_movement_step(c.token,2),failure+" failed to stop step")
  assert(u.x==1 and u.spent==2)
  assert(not s.abort_movement(c.token+1) and s.busy)
  assert(s.abort_movement(c.token) and not s.busy)
  assert(not s.commit_movement_step(c.token,2))
 var catalog:Dictionary={}
 for unit in JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json")).units:catalog[unit.id]=unit
 preload("res://movement_test.gd").run()
 preload("res://turn_test.gd").run(catalog)
 preload("res://enemy_policy_test.gd").run(catalog)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 u=view.controller.selected()
 var route:Dictionary={}
 for candidate in view.controller.legal_moves().values():
  if candidate.path.size()==3:route=candidate;break
 assert(not route.is_empty())
 var origin=Vector2i(u.x,u.y);var spent=u.spent
 view.move_selected(route.p)
 assert(Vector2i(u.x,u.y)==origin and u.spent==spent,"Position/cost committed before animation")
 for frame in 300:
  await process_frame
  if view.controller.pending.get("next",0)==2:break
 assert(Vector2i(u.x,u.y)==route.path[1] and view.controller.busy)
 var partial=u.spent
 view.controller.field.blocked.append(preload("res://movement_rules.gd").key(route.p))
 for frame in 300:
  await process_frame
  if not view.controller.busy:break
 assert(not view.controller.busy and Vector2i(u.x,u.y)==route.path[1] and u.spent==partial)
 assert(view.views[u.id].position.distance_to(view.grounded_position(preload("res://movement_rules.gd").world(route.path[1])))<0.001,"Aborted step left visual ahead of authoritative position")
 app.show_setup();await process_frame
 print("MOVEMENT_COMMIT_GATE_PASS: per-step water costs/threshold; stale/duplicate/order gates; changed obstacle/water/death/budget/occupancy; native interrupted route; source movement/turn/AI regression")
 quit()
