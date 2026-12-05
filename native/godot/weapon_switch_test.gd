extends SceneTree
const Actor=preload("res://actor.gd")
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var s=view.controller
 var friends=s.state.units.filter(func(u):return u.team=="friendly")
 var unit=friends[0];s.selected_id=unit.id
 var actor=view.views[unit.id];var other=view.views[friends[1].id]
 actor.paused=true;other.paused=true;other.set_action("move",0.37)
 var neighbor=other.pose_signature();var other_clock=other.clock
 var skeleton=actor.skeleton;var player=actor.player
 var original=actor.definition.weaponVariants["composite-longbow"]
 var before_count=actor.model.get_child_count()
 unit.spent=1.0;unit.ammo=17;unit.shots_remaining=1;unit.attacks_remaining=1
 var hp=unit.hp;var selected=s.selected_id
 assert(not view.switch_weapon("flail"),"Unowned weapon was granted")
 s.busy=true;assert(not view.switch_weapon("long-sword"));s.busy=false
 var max_error:=0.0
 for iteration in 8:
  assert(view.switch_weapon("long-sword"))
  assert(actor.active_weapon=="long-sword" and actor.attack_slot()=="one-handed-shield")
  assert(actor.equipment.has("shield") and unit.combat.shieldBonus==1 and unit.combat.ac==original.combat.ac-1)
  assert(unit.combat.ranged==null and unit.combat.weapon.melee)
  assert(unit.combat.attackBonus==1 and unit.combat.damageBonus==1,"Original elf sword bonuses missing")
  var variant:Dictionary=actor.definition.weaponVariants["long-sword"]
  for slot in ["idle","move","one-handed-shield"]:
   actor.set_action(slot)
   var actual_slot:String=variant.actions.get(slot,slot)
   var assignment:Dictionary=actor.definition.assignments[actual_slot]
   actor.clock=(float(assignment.end)-float(assignment.start))*0.45/float(assignment.get("speed",1));actor.sample()
   for reference in variant.references[actual_slot]:
    var bone:int=actor.skeleton.find_bone(reference.name)
    var actual:Vector3=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone).origin
    assert(actual.distance_to(Vector3(reference.position[0],reference.position[1],reference.position[2]))<0.002)
   for reference in variant.equipmentReferences[actual_slot]:
    var actual:Transform3D=actor.model.global_transform.affine_inverse()*actor.equipment[reference.slot].root.global_transform
    var expected:Transform3D=Actor.matrix_from_array(reference.matrix)
    for point in [Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
     max_error=maxf(max_error,(actual*point).distance_to(expected*point))
     assert((actual*point).distance_to(expected*point)<0.003,"Alternate equipment differs from original attachment")
  assert(view.switch_weapon("composite-longbow"))
  assert(not actor.equipment.has("shield") and unit.combat.shieldBonus==0)
  assert(unit.combat.attackBonus==0 and unit.combat.damageBonus==0)
  assert(unit.combat.ranged.hitBonus==1 and unit.combat.ranged.damageBonus==1)
  assert(actor.attack_slot()=="bow" and actor.definition.equipment[0].has("projectileSocket"))
  actor.set_action("bow",0.2);assert(actor.projectile_release_point().is_finite())
  assert(unit.spent==1 and unit.ammo==17 and unit.shots_remaining==1 and unit.attacks_remaining==1 and unit.hp==hp)
  assert(s.selected_id==selected and actor.skeleton==skeleton and actor.player==player)
  assert(actor.model.get_child_count()==before_count,"Equipment nodes accumulate")
  assert(other.pose_signature()==neighbor and other.clock==other_clock and other.active_weapon=="composite-longbow")
  assert(s.catalog[unit.definition_id].combat.weapon.item=="composite-longbow","Shared metadata mutated")
  assert(original.combat.inventory.filter(func(i):return i.type=="Ammo")[0].qty==20,"Shared inventory mutated")
 # Switching never replenishes an exhausted budget, including after a round starts with sword held.
 unit.attacks_remaining=0;unit.shots_remaining=0
 assert(view.switch_weapon("long-sword") and view.switch_weapon("composite-longbow"))
 assert(unit.attacks_remaining==0 and unit.shots_remaining==0)
 assert(view.switch_weapon("long-sword"))
 s.turns.start_round(s.state.units,func():return 1)
 s.selected_id=unit.id
 assert(unit.shots_remaining==2)
 unit.shots_remaining=1
 assert(view.switch_weapon("composite-longbow") and unit.shots_remaining==1 and unit.ammo==17)
 # Real inventory command buttons invoke the same checked transaction.
 var hud=app.screen.get_child(0);hud.show_info(true)
 var sword:Button
 for button in hud.inventory_controls.get_children():
  if button is Button and "Long Sword".to_lower() in button.text.to_lower():sword=button
 assert(is_instance_valid(sword) and not sword.disabled)
 sword.pressed.emit();assert(actor.active_weapon=="long-sword")
 hud.popup.hide()
 # An equipped sword can execute the live production attack path.
 var target=s.state.units.filter(func(u):return u.team=="hostile")[0]
 s.field={"radius":12,"blocked":[],"edges":[],"depths":{}}
 unit.x=0;unit.y=0;unit.spent=0;unit.attacks_remaining=2;target.x=1;target.y=0;target.hp=1000
 for u in s.state.units:view.views[u.id].position=view.grounded_position(preload("res://movement_rules.gd").world(Vector2i(u.x,u.y)))
 actor.paused=false
 await view.attack_selected(target.id)
 assert(unit.attacks_remaining==1 and not s.busy and actor.action=="idle")
 assert(view.switch_weapon("composite-longbow"))
 await view.attack_selected(target.id)
 assert(unit.ammo==16 and unit.shots_remaining==0 and not s.busy)
 app.show_setup();await process_frame;await process_frame
 print("WEAPON_SWITCH_GATE_PASS: repeated owned switches; source pose/socket parity; shield AC; no refills/leaks; independent skeletons/clocks; UI; live melee and bow; max fit error=",max_error)
 quit()
