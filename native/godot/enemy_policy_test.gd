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
			var before:Dictionary=session.state.duplicate(true)
			for u in before.units:u.erase("ai_memory")
			var decision := Policy.choose(session)
			var after:Dictionary=session.state.duplicate(true)
			for u in after.units:u.erase("ai_memory")
			assert(before==after,"Planner mutated gameplay state beyond source perception memory")
			match decision.kind:
				"attack":
					var command := session.begin_attack(decision.target)
					assert(not command.is_empty(),"AI chose illegal target")
					session.resolve_attack(command.token,func(sides): return sides)
					assert(session.finish_attack(command.token))
				"weapon":assert(session.switch_weapon(decision.item))
				"escape":assert(session.escape_selected())
				"move":
					var command := session.move_to(decision.cell,decision.get("path",[]))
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
	assert(Policy.choose(session).get("item")=="long-sword","Out of ammo did not select owned melee backup")
	while not str(session.selected().definition_id).begins_with("orc-warrior"): session.end_turn()
	var unit := session.selected()
	for dir in preload("res://movement_rules.gd").DIRS:
		session.field.blocked.append(preload("res://movement_rules.gd").key(Vector2i(unit.x,unit.y)+dir))
	assert(Policy.choose(session).kind=="end","Surrounded unit did not end turn")
	print("AI_POLICY_GATE_PASS: ",victories," seeded completed battles; perception-only decision state; legal commands; no ammo; trapped unit")
