extends SceneTree
func _initialize() -> void:
 var E=preload("res://projectile_environment.gd")
 var close=E.scatter(Vector3.ZERO,Vector3(1.5,0,0),1,Vector4(0.5,0,0,0))
 assert(close.x>1.5,"Close miss must overshoot")
 var short_hit=E.scatter(Vector3.ZERO,Vector3(9,0,0),6,Vector4(0.5,0,0,0))
 assert(short_hit.x<9 and short_hit.x>0)
 var field={"walls":[{"id":"far","a":{"x":128,"y":-63},"b":{"x":128,"y":63},"blocksLOS":true},{"id":"near","a":{"x":64,"y":-63},"b":{"x":64,"y":63},"blocksLOS":true}]}
 var hit=E.destination(Vector3.ZERO,Vector3(6,0,0),field)
 assert(hit.kind=="wall" and hit.wall_id=="near" and absf(hit.point.x-1.5)<0.00001)
 var catalog: Dictionary={}
 for unit in JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json")).units:catalog[unit.id]=unit
 var C=preload("res://encounter_config.gd")
 var S=preload("res://combat_session.gd").new()
 assert(S.setup(C.create_session(C.defaults("validation-field"),catalog),catalog))
 while S.selected().definition_id!="wood-elf-archer":S.end_turn()
 var actor=S.selected();var target: Dictionary={}
 for unit in S.state.units:
  if S.can_attack(unit):target=unit;break
 assert(not target.is_empty())
 var command=S.begin_attack(target.id);var hp=target.hp;var ammo=actor.ammo
 var prepared=S.prepare_attack_result(command.token,func(sides):return sides)
 assert(prepared.hit and target.hp==hp and actor.ammo==ammo-1)
 assert(S.prepare_attack_result(command.token,func(_sides):assert(false);return 1)==prepared)
 assert(actor.ammo==ammo-1)
 assert(S.resolve_attack(command.token).hit and target.hp<hp)
 assert(S.resolve_attack(command.token).is_empty())
 print("PROJECTILE_ENVIRONMENT_GATE_PASS: scatter policy, nearest wall, prepared hit, no early damage, one ammo debit, one impact")
 quit()
