extends SceneTree
const B=preload("res://attack_budget.gd")
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var fixtures=JSON.parse_string(FileAccess.get_file_as_string("res://generated/attack-budget-fixtures.json"))
 for fixture in fixtures:assert(B.melee({"attackBudget":fixture.policy},int(fixture.round))==int(fixture.expected),"Browser attack rate differs")
 var turns=preload("res://turn_order.gd").new()
 var units=[{"id":"a","alive":true,"combat":{"attackBudget":{"kind":"repository","rate":1.5}}}]
 turns.start_round(units,func():return 1);assert(units[0].attacks_remaining==1)
 turns.start_round(units,func():return 1);assert(units[0].attacks_remaining==2)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.draft.groups[0].unit_id="orc-warrior"
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var actor=view.controller.state.units.filter(func(u):return u.team=="friendly")[0]
 var target=view.controller.state.units.filter(func(u):return u.team=="hostile")[0]
 view.controller.field={"radius":12,"blocked":[],"edges":[],"depths":{}}
 for unit in view.controller.state.units:unit.x=6;unit.y=unit.deployment_index+3
 actor.x=0;actor.y=0;target.x=1;target.y=0;target.hp=1000
 actor.attacks_remaining=2;view.controller.selected_id=actor.id
 for unit in view.controller.state.units:view.views[unit.id].position=view.grounded_position(preload("res://movement_rules.gd").world(Vector2i(unit.x,unit.y)))
 assert(view.views[actor.id].attack_slot()=="one-handed-swing")
 var hp=target.hp
 # Force an ordinary successful roll, avoiding critical holds for this sequence.
 var rng=RandomNumberGenerator.new();var chosen=0
 for seed_value in 1000:
  rng.seed=seed_value
  if rng.randi_range(1,20)==19:chosen=seed_value;break
 view.controller.random.seed=chosen
 await view.attack_selected(target.id)
 assert(target.hp<hp and actor.attacks_remaining==1)
 assert(view.controller.selected_id==actor.id and not view.controller.busy,"First attack ended multi-attack turn")
 view.controller.random.seed=chosen
 await view.attack_selected(target.id)
 assert(actor.attacks_remaining==0 and view.controller.selected_id!=actor.id and not view.controller.busy)
 app.show_setup();await process_frame;await process_frame
 print("ATTACK_BUDGET_GATE_PASS: ",fixtures.size()," original rate fixtures; alternating reset; two production melee attacks; keep/advance turn; equipped profile")
 quit()
