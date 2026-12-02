extends SceneTree
const Config=preload("res://encounter_config.gd")
const Session=preload("res://combat_session.gd")
const Move=preload("res://movement_rules.gd")
func _initialize() -> void:call_deferred("run")
func arrange(s) -> Array:
 s.field={"radius":12,"blocked":[],"edges":[],"depths":{}}
 var mover:Dictionary={};var enemies:Array=[]
 for unit in s.state.units:
  unit.x=7;unit.y=unit.deployment_index+1
  if unit.team=="friendly" and mover.is_empty():mover=unit
  elif unit.team=="hostile":enemies.append(unit)
 mover.x=0;mover.y=0;mover.hp=100;mover.spent=0;mover.move=6
 enemies[0].x=-1;enemies[0].y=0;enemies[1].x=-1;enemies[1].y=1
 s.selected_id=mover.id
 return [mover,enemies]
func run() -> void:
 var catalog:Dictionary={}
 for unit in JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json")).units:catalog[unit.id]=unit
 var s=Session.new();assert(s.setup(Config.create_session(Config.defaults("validation-field"),catalog),catalog))
 var arranged=arrange(s);var mover=arranged[0];var enemies=arranged[1]
 var R=preload("res://reaction_rules.gd")
 assert(not R.eligible(s.field,enemies[0],mover,Vector2i(0,-1)),"Circling within reach provoked")
 assert(R.eligible(s.field,enemies[0],mover,Vector2i(1,0)))
 s.field.edges=["-1,0:0,0"];assert(not R.eligible(s.field,enemies[0],mover,Vector2i(1,0)));s.field.edges=[]
 for effect in ["sleep","unconscious","stunned"]:
  enemies[0].effects=[{"id":effect}];assert(not R.eligible(s.field,enemies[0],mover,Vector2i(1,0)))
 enemies[0].effects=[]
 enemies[0].attacks_remaining=0;enemies[0].full_move=true
 var c=s.move_to(Vector2i(1,0));s.begin_movement_step(c.token,1)
 var ids=s.prepare_leaving_attacks(c.token,1);assert(ids.size()==2 and ids[0]<ids[1])
 assert(not s.commit_movement_step(c.token,1),"Move committed before free strikes")
 var hp=mover.hp
 assert(s.resolve_leaving_attack(c.token+1,1,ids[0]).is_empty())
 assert(s.resolve_leaving_attack(c.token,1,ids[0],func(sides):return sides).hit)
 assert(mover.hp<hp and enemies[0].attacks_remaining==0 and s.selected_id==mover.id and s.busy)
 assert(s.resolve_leaving_attack(c.token,1,ids[0]).is_empty())
 s.resolve_leaving_attack(c.token,1,ids[1],func(_sides):return 1)
 assert(s.commit_movement_step(c.token,1) and s.finish_movement(c.token))
 # Lethal first strike suppresses the second roll and prevents movement payment.
 arranged=arrange(s);mover=arranged[0];mover.hp=1
 c=s.move_to(Vector2i(1,0));s.begin_movement_step(c.token,1);ids=s.prepare_leaving_attacks(c.token,1)
 assert(s.resolve_leaving_attack(c.token,1,ids[0],func(sides):return sides).killed)
 assert(s.resolve_leaving_attack(c.token,1,ids[1],func(_sides):assert(false);return 1).is_empty())
 assert(not s.commit_movement_step(c.token,1) and mover.x==0 and mover.spent==0)
 assert(s.abort_movement(c.token))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 arranged=arrange(view.controller);mover=arranged[0];mover.hp=1
 for unit in view.controller.state.units:view.views[unit.id].position=view.grounded_position(Move.world(Vector2i(unit.x,unit.y)))
 var wheel:=InputEventMouseButton.new();wheel.pressed=true;wheel.button_index=MOUSE_BUTTON_WHEEL_UP
 for i in 100:view._unhandled_input(wheel)
 assert(is_equal_approx(view.camera.size,4.0))
 wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
 for i in 100:view._unhandled_input(wheel)
 assert(is_equal_approx(view.camera.size,50.0))
 var rng=RandomNumberGenerator.new()
 for seed_value in 1000:
  rng.seed=seed_value
  if rng.randi_range(1,20)==20:view.controller.random.seed=seed_value;break
 await view.move_selected(Vector2i(1,0))
 assert(not mover.alive and mover.x==0 and mover.spent==0 and not view.controller.busy)
 assert(view.controller.selected_id!=mover.id,"Dead mover retained turn")
 assert(view.views[mover.id].action=="death")
 var fallen=view.views[mover.id]
 assert(fallen.death_placement.start.distance_to(view.grounded_position(Move.world(Vector2i.ZERO)))<0.001)
 assert(fallen.position.distance_to(fallen.death_placement.end)<0.001)
 assert(view.corpse_reservations.size()==1)
 app.show_setup();await process_frame;await process_frame
 print("LEAVING_REACH_GATE_PASS: eligibility/circling/wall/status; stable order; no budget debit; stale/duplicate; lethal stops later attacks/movement; GPU death/turn cleanup; zoom 4..50")
 quit()
