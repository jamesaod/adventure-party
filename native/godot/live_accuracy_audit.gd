extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;v.combat_camera.set_enabled(false)
 var archer:Dictionary=v.controller.state.units.filter(func(u):return u.combat.get("ranged")!=null)[0]
 var target:Dictionary=v.controller.state.units.filter(func(u):return u.team!=archer.team)[0]
 print("LIVE_STATS ",JSON.stringify({"archer":archer.combat,"target":target.combat}))
 v.controller.field={"id":"outdoor-field","radius":30,"blocked":[],"edges":[],"depths":{}}
 archer.x=0;archer.y=0;target.x=4;target.y=0
 target.facing=v.controller.direction_toward(Vector2i(4,0),Vector2i.ZERO)
 for u in [archer,target]:v.views[u.id].position=v.grounded_position(preload("res://movement_rules.gd").world(Vector2i(u.x,u.y)))
 var count:=0;var hits:=0;var damaged:=0;var expected_total:=0.;var first20:=0
 Engine.time_scale=8.
 for shot in 100:
  v.controller.selected_id=archer.id;v.controller.state.phase="combat-test"
  archer.shots_remaining=2;archer.ammo=1000;archer.spent=0.;archer.full_move=false
  target.hp=10000;target.max_hp=10000;target.alive=true
  await v.attack_selected(target.id)
  var result:Dictionary=v.controller.last_attack_outcome
  assert(not result.is_empty(),"Missing live result")
  count+=1
  if result.hit:hits+=1
  if shot<20 and result.hit:first20+=1
  if target.hp<10000:damaged+=1
  assert((target.hp<10000)==bool(result.hit),"Damage differs from hit roll")
  assert(10000-target.hp==result.damage,"Incorrect HP loss")
  var expected:=0
  for die in range(1,21):
   if die==20 or (die!=1 and die+float(result.attackModifier)>=float(result.targetNumber)):expected+=1
  expected_total+=expected/20.
  print("LIVE_SHOT ",shot+1," roll=",result.rawRoll," modifier=",result.attackModifier," target=",result.targetNumber," hit=",result.hit," hp_loss=",10000-target.hp)
 print("LIVE_ACCURACY_PASS shots=",count," hits=",hits," damaged=",damaged," expected_hits=",expected_total," first20_hits=",first20)
 Engine.time_scale=1.
 root.get_node("EvaluationShutdown").shutdown()
