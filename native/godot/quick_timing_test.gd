extends SceneTree
func _initialize() -> void:call_deferred("run")
func escape(hud) -> void:
 var event:=InputEventKey.new();event.keycode=KEY_ESCAPE;event.pressed=true
 hud._input(event)
func run() -> void:
 var T=preload("res://combat_timing.gd")
 assert(T.result_hold({"hit":false,"rawRoll":7})==0.0)
 assert(T.result_hold({"hit":true,"rawRoll":12})==1.0)
 assert(T.result_hold({"hit":false,"rawRoll":1})==1.5)
 assert(T.result_hold({"hit":true,"rawRoll":20})==1.5)
 assert(T.result_hold({"hit":true,"rawRoll":20,"killed":true},{"start":0,"end":4,"speed":2})==2.0,"Death/message holds must overlap")
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var hud=app.screen.get_child(0)
 var actor=view.controller.state.units.filter(func(u):return u.team=="friendly" and u.combat.get("ranged")!=null)[0]
 view.controller.selected_id=actor.id
 var id=actor.id
 assert(actor.team=="friendly" and actor.combat.ranged!=null)
 # Queued cancellation must win before the deferred turn begins.
 var quick:=InputEventKey.new();quick.keycode=KEY_Q;quick.ctrl_pressed=true;quick.pressed=true
 quick.shift_pressed=true;hud._input(quick);assert(view.ai.quick_units.is_empty())
 quick.shift_pressed=false;quick.echo=true;hud._input(quick);assert(view.ai.quick_units.is_empty())
 quick.echo=false;hud._input(quick);assert(view.ai.quick_units.size()==2)
 for unit in view.controller.state.units:
  assert(view.ai.quick_units.has(unit.id)==(unit.team=="friendly"))
 escape(hud);await process_frame;await process_frame
 assert(view.ai.quick_units.is_empty() and not view.ai.running and not view.controller.busy)
 assert(app.preview==view and view.controller.selected_id==id)
 var target:Dictionary={}
 for unit in view.controller.state.units:
  if view.controller.can_attack(unit):target=unit;break
 assert(not target.is_empty());target.hp=1000;target.max_hp=1000
 # Isolate the timing fixture from authored target selection and saved map layout.
 for other in view.controller.state.units:
  if other.team!=actor.team and other.id!=target.id:other.alive=false;view.views[other.id].visible=false
 view.controller.field={"radius":17,"blocked":[],"edges":[],"depths":{}}
 actor.x=0;actor.y=0;target.x=9;target.y=0
 for u in [actor,target]:view.views[u.id].position=view.grounded_position(preload("res://movement_rules.gd").world(Vector2i(u.x,u.y)))
 var rng=RandomNumberGenerator.new()
 for seed_value in 1000:
  rng.seed=seed_value
  if rng.randi_range(1,20)==20:view.controller.random.seed=seed_value;break
 var ammo=actor.ammo
 assert(view.ai.enable_quick())
 for frame in 600:
  await process_frame
  if target.hp<1000:break
 assert(target.hp<1000 and view.controller.busy,"No impact/hold reached")
 var impact=Time.get_ticks_msec()
 escape(hud)
 assert(view.ai.quick_units.is_empty() and view.controller.busy and app.preview==view)
 for frame in 600:
  await process_frame
  if not view.ai.running and not view.controller.busy:break
 assert(not view.ai.running and not view.controller.busy)
 assert(Time.get_ticks_msec()-impact>=1400,"Critical result hold skipped")
 assert(actor.ammo==ammo-1 and view.controller.selected_id==id,"Cancelled Quick fired again or ended turn")
 for frame in 10:await process_frame
 assert(actor.ammo==ammo-1)
 # Universal friendly policy: also drive a melee profile, cancel during movement.
 assert(view.switch_weapon("long-sword"));actor.combat.behavior.style="melee";actor.attacks_remaining=1
 actor.spent=0.0;actor.full_move=false
 assert(view.ai.enable_quick(true))
 for frame in 60:
  await process_frame
  if view.controller.busy:break
 assert(view.controller.pending.get("kind")=="move")
 escape(hud)
 for frame in 1000:
  await process_frame
  if not view.ai.running and not view.controller.busy:break
 assert(not view.ai.running and not view.controller.busy and view.ai.quick_units.is_empty())
 assert(view.controller.selected_id==id,"Movement cancellation consumed turn")
 assert(view.views[id].position.distance_to(view.grounded_position(preload("res://movement_rules.gd").world(Vector2i(actor.x,actor.y))))<0.001)
 # The driver, not a manual test switch, draws the saved sword under pressure.
 actor.x=0;actor.y=0;target.x=1;target.y=0
 actor.spent=0.0;actor.full_move=false;actor.attacks_remaining=1;actor.shots_remaining=1
 assert(view.switch_weapon("composite-longbow"))
 actor.combat.behavior.style="ranged"
 for u in [actor,target]:view.views[u.id].position=view.grounded_position(preload("res://movement_rules.gd").world(Vector2i(u.x,u.y)))
 assert(view.ai.enable_quick())
 for frame in 300:
  await process_frame
  if view.controller.busy:break
 assert(view.views[id].active_weapon=="long-sword" and actor.combat.weapon.item=="long-sword")
 assert(view.views[id].equipment.has("shield") and actor.combat.shieldBonus==1)
 assert(view.controller.pending.get("kind")=="attack")
 escape(hud)
 for frame in 1000:
  await process_frame
  if not view.ai.running and not view.controller.busy:break
 assert(not view.ai.running and not view.controller.busy)
 var weak=weakref(view.ai)
 app.show_setup();await process_frame;await process_frame;assert(weak.get_ref()==null)
 print("QUICK_TIMING_GATE_PASS: hit/miss/critical/death holds; queued and active Escape cancel all; one shot; movement settles; manual control; cleanup")
 quit()
