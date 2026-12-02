extends RefCounted
const Config=preload("res://encounter_config.gd")
const Session=preload("res://combat_session.gd")
const Policy=preload("res://enemy_policy.gd")
static func run(catalog: Dictionary) -> void:
	var victories := 0
	for seed_value in 12:
		var config := Config.defaults("validation-field"); config.seed=seed_value
		var session := Session.new(); assert(session.setup(Config.create_session(config,catalog),catalog))
		for step in 250:
			if session.state.phase=="finished": break
			var before := JSON.stringify(session.state)
			var decision := Policy.choose(session)
			assert(before==JSON.stringify(session.state),"Planner mutated battle state")
			match decision.kind:
				"attack":
					var command := session.begin_attack(decision.target)
					assert(not command.is_empty(),"AI chose illegal target")
					session.resolve_attack(command.token,func(sides): return sides)
					assert(session.finish_attack(command.token))
				"move":
					var command := session.move_to(decision.cell)
					assert(not command.is_empty(),"AI chose illegal movement")
					for i in range(1,command.path.size()):
						assert(not session.begin_movement_step(command.token,i).is_empty())
						assert(session.commit_movement_step(command.token,i))
					assert(session.finish_movement(command.token))
				_: assert(session.end_turn())
		assert(session.state.phase=="finished","AI made no bounded progress seed "+str(seed_value))
		victories+=1
	var config := Config.defaults("validation-field")
	var session := Session.new(); assert(session.setup(Config.create_session(config,catalog),catalog))
	while session.selected().definition_id!="wood-elf-archer": session.end_turn()
	session.selected().ammo=0
	assert(Policy.choose(session).kind=="end","Out of ammo did not end turn")
	while session.selected().definition_id!="orc-warrior": session.end_turn()
	var unit := session.selected()
	for dir in preload("res://movement_rules.gd").DIRS:
		session.field.blocked.append(preload("res://movement_rules.gd").key(Vector2i(unit.x,unit.y)+dir))
	assert(Policy.choose(session).kind=="end","Surrounded unit did not end turn")
	print("AI_POLICY_GATE_PASS: ",victories," seeded completed battles; pure decisions; legal commands; no ammo; trapped unit")
