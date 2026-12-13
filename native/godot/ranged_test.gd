extends RefCounted
const Session=preload("res://combat_session.gd")
const Config=preload("res://encounter_config.gd")
const Ranged=preload("res://ranged_rules.gd")
static func run(catalog: Dictionary) -> void:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/physical-attack-fixtures.json"))
	for item in data.ranges:
		assert(JSON.parse_string(JSON.stringify(Ranged.range_band(item.distance,item.increment,item.maximum)))==item.expected)
	var field := {"blocked":["0,0"],"edges":[]}
	assert(not Ranged.clear_line(field,Vector2i(-2,0),Vector2i(2,0)))
	assert(not Ranged.clear_line(field,Vector2i(2,0),Vector2i(-2,0)))
	assert(Ranged.clear_line(field,Vector2i(-2,2),Vector2i(2,2)))
	field={"blocked":[],"edges":["0,0:1,0"]}
	assert(not Ranged.clear_line(field,Vector2i(-2,0),Vector2i(2,0)))
	assert(Ranged.clear_line(field,Vector2i(0,2),Vector2i(2,2)))
	var s := Session.new()
	var setup_ok:bool=s.setup(Config.create_session(Config.defaults("validation-field"),catalog),catalog)
	assert(setup_ok)
	while s.selected().definition_id!="wood-elf-archer": s.end_turn()
	var actor := s.selected()
	var target: Dictionary=s.state.units[-1]
	actor.x=6; actor.y=0; target.x=10; target.y=0; target.facing=3; target.hp=100
	assert(actor.ammo==20 and actor.shots_remaining==2)
	assert(actor.combat.ranged.hitBonus==1 and actor.combat.ranged.damageBonus==1)
	actor.ammo=0; assert(not s.can_attack(target)); actor.ammo=20
	actor.full_move=true; assert(not s.can_attack(target)); actor.full_move=false
	target.x=25; assert(not s.can_attack(target)); target.x=10
	s.field.blocked.append("8,0"); assert(s.begin_attack(target.id).is_empty()); s.field.blocked.erase("8,0")
	assert(actor.ammo==20 and actor.shots_remaining==2)
	var command := s.begin_attack(target.id)
	assert(actor.ammo==20 and actor.shots_remaining==1)
	var prepared := s.prepare_attack_result(command.token,func(sides): return sides)
	assert(prepared.hit and s.attack_log.total==0)
	s.prepare_attack_result(command.token)
	assert(s.attack_log.total==0)
	var outcome := s.resolve_attack(command.token,func(sides): return sides)
	assert(outcome.damage==7 and target.hp==93 and actor.ammo==19)
	assert(s.resolve_attack(command.token).is_empty() and actor.ammo==19)
	var first_finished:bool=s.finish_attack(command.token)
	assert(first_finished and s.selected_id==actor.id,"First bow shot ended turn")
	command=s.begin_attack(target.id)
	var miss := s.resolve_attack(command.token,func(_sides): return 1)
	assert(not miss.hit and actor.ammo==18 and target.hp==93)
	var second_finished:bool=s.finish_attack(command.token)
	assert(second_finished and s.selected_id!=actor.id,"Second shot did not end turn")
	assert(s.attack_log.total==2 and s.attack_log.hits==1)
	assert(s.attack_log.rows.size()==2 and s.attack_log.text().contains("50.0% hit rate"))
	assert(FileAccess.get_file_as_string(s.attack_log.path).contains("d20=20"))
	var rounds: int= s.turns.round_number
	while s.turns.round_number==rounds: s.end_turn()
	assert(actor.shots_remaining==2 and actor.ammo==18,"Round reset restored spent ammo")
	print("RANGED_GATE_PASS: ",data.ranges.size()," browser range cases; solid/edge obstruction; ammo; elf bonuses; full move; two shots; miss; duplicate impact; round reset")
