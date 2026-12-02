extends SceneTree
const C=preload("res://encounter_config.gd")
const S=preload("res://combat_session.gd")
const M=preload("res://movement_rules.gd")
func _initialize() -> void:call_deferred("run")
func config() -> Dictionary:
 var c=C.defaults("validation-field");c.groups[0].unit_id="orc-warrior";return c
func arrange(s) -> Array:
 s.field={"radius":12,"blocked":[],"edges":[],"depths":{}}
 var f=s.state.units.filter(func(u):return u.team=="friendly")
 var h=s.state.units.filter(func(u):return u.team=="hostile")
 f[0].x=0;f[0].y=0;f[1].x=0;f[1].y=1
 h[0].x=2;h[0].y=0;h[0].hp=100;h[1].x=-1;h[1].y=0
 for u in s.state.units:u.guard=false;u.guard_baseline=[];u.spent=0;u.full_move=false
 s.selected_id=f[0].id
 return [f,h]
func step(s,mover,destination):
 s.selected_id=mover.id
 var command=s.move_to(destination);assert(not command.is_empty())
 assert(not s.begin_movement_step(command.token,1).is_empty())
 assert(s.commit_movement_step(command.token,1))
 return command
func run() -> void:
 var catalog:Dictionary={}
 for unit in JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json")).units:catalog[unit.id]=unit
 var s=S.new();assert(s.setup(C.create_session(config(),catalog),catalog))
 var a=arrange(s);var f=a[0];var h=a[1];var g=f[0];var mover=h[0]
 g.spent=1;assert(not s.choose_guard());g.spent=0
 assert(s.choose_guard() and g.guard)
 assert(g.guard_baseline.has(h[1].id) and not g.guard_baseline.has(mover.id))
 assert(not s.guard_eligible(g,h[1]),"Already adjacent enemy provoked")
 mover.x=1;s.field.edges=["0,0:1,0"]
 assert(not s.guard_eligible(g,mover),"Guard struck through wall")
 s.field.edges=[];mover.x=2
 f[1].guard=true
 var c=step(s,mover,Vector2i(1,0))
 var ids=s.prepare_guard_attacks(c.token,1)
 assert(ids==[g.id],"Player guard must select first eligible ID")
 assert(not s.finish_movement(c.token) and s.begin_movement_step(c.token,2).is_empty())
 assert(not s.begin_guard_attack(c.token+1,1,g.id))
 var budget=g.attacks_remaining
 assert(s.begin_guard_attack(c.token,1,g.id) and not g.guard and g.guard_baseline.is_empty())
 assert(not s.begin_guard_attack(c.token,1,g.id))
 assert(s.resolve_guard_attack(c.token,1,g.id,func(_sides):return 1).hit==false)
 assert(g.attacks_remaining==budget and s.resolve_guard_attack(c.token,1,g.id).is_empty())
 assert(f[1].guard,"Unselected friendly guard was consumed")
 assert(s.finish_guard_attacks(c.token,1) and s.finish_movement(c.token))
 # Expire at that guard's next action, not at an unrelated round boundary.
 g.guard=true;g.guard_baseline=[h[1].id]
 s.turns.order=[mover.id,g.id];s.turns.index=0;s.selected_id=mover.id
 assert(s.end_turn() and s.selected_id==g.id and not g.guard and g.guard_baseline.is_empty())
 # Multiple MOB guards, lethal first strike: untouched second stance remains.
 a=arrange(s);f=a[0];h=a[1];mover=f[0];mover.x=2;mover.y=0;mover.hp=1
 f[1].x=6;f[1].y=0
 h[0].x=0;h[0].y=0;h[1].x=0;h[1].y=1
 for guarder in h:guarder.guard=true
 c=step(s,mover,Vector2i(1,0));ids=s.prepare_guard_attacks(c.token,1);assert(ids.size()==2)
 assert(s.begin_guard_attack(c.token,1,ids[0]))
 assert(s.resolve_guard_attack(c.token,1,ids[0],func(sides):return sides).killed)
 assert(not s.begin_guard_attack(c.token,1,ids[1]) and h[1].guard)
 assert(s.finish_guard_attacks(c.token,1))
 assert(mover.x==1 and mover.spent==1,"Guard must resolve AFTER entry commits")
 assert(s.abort_movement(c.token))
 # GPU path and wired command button with actual melee equipment.
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.draft=config();app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 a=arrange(view.controller);f=a[0];h=a[1];g=f[0];mover=h[0];mover.hp=1
 for u in view.controller.state.units:view.views[u.id].position=view.grounded_position(M.world(Vector2i(u.x,u.y)))
 view.refresh();var hud=app.screen.get_child(0)
 assert(not hud.guard_button.disabled);hud.guard_button.pressed.emit();assert(g.guard)
 view.controller.selected_id=mover.id
 var rng=RandomNumberGenerator.new()
 for seed_value in 1000:
  rng.seed=seed_value
  if rng.randi_range(1,20)==20:view.controller.random.seed=seed_value;break
 await view.move_selected(Vector2i(1,0))
 assert(not mover.alive and mover.x==1 and mover.spent==1 and not g.guard)
 assert(not view.controller.busy and view.controller.selected_id!=mover.id)
 var fallen=view.views[mover.id]
 assert(fallen.death_placement.start.distance_to(view.grounded_position(M.world(Vector2i(1,0))))<0.001)
 assert(fallen.position.distance_to(fallen.death_placement.end)<0.001)
 assert(view.corpse_reservations.size()==1)
 app.show_setup();await process_frame;await process_frame
 print("GUARD_GATE_PASS: no movement; baseline exclusion; first player guard; MOB order; consumed once; no normal attack debit; expiry; lethal entry retains paid step/stops route; UI/GPU cleanup")
 quit()
