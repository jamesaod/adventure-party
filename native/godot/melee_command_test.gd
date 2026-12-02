extends RefCounted
const Session=preload("res://combat_session.gd")
const Config=preload("res://encounter_config.gd")
const Rules=preload("res://movement_rules.gd")
static func fresh(catalog: Dictionary):
	var config := Config.defaults("validation-field")
	config.groups=[{"unit_id":"orc-warrior","team":"friendly","count":1},{"unit_id":"orc-warrior","team":"hostile","count":2}]
	var s := Session.new()
	assert(s.setup(Config.create_session(config,catalog),catalog))
	var actor: Dictionary=s.state.units[0]
	while s.selected_id!=actor.id: assert(s.end_turn())
	for i in 3:
		s.state.units[i].x=6+i; s.state.units[i].y=0
		s.state.units[i].hp=8; s.state.units[i].max_hp=8
		s.state.units[i].facing=3
	return s

static func run(catalog: Dictionary) -> void:
	var s=fresh(catalog)
	var actor: Dictionary=s.selected(); var target: Dictionary=s.state.units[1]
	assert(s.begin_attack("missing").is_empty())
	assert(s.begin_attack(actor.id).is_empty())
	assert(s.begin_attack(s.state.units[2].id).is_empty(),"Distant melee accepted")
	target.alive=false; assert(s.begin_attack(target.id).is_empty()); target.alive=true
	target.fled=true; assert(s.begin_attack(target.id).is_empty()); target.fled=false
	actor.full_move=true; assert(s.begin_attack(target.id).is_empty()); actor.full_move=false
	actor.attacks_remaining=0; assert(s.begin_attack(target.id).is_empty()); actor.attacks_remaining=1
	s.field.edges.append("6,0:7,0"); assert(s.begin_attack(target.id).is_empty()); s.field.edges.clear()
	var command: Dictionary=s.begin_attack(target.id)
	assert(not command.is_empty() and s.busy and actor.attacks_remaining==0)
	assert(not s.end_turn() and s.move_to(Vector2i(6,-1)).is_empty())
	assert(s.begin_attack(target.id).is_empty())
	assert(not s.finish_movement(command.token),"Movement callback unlocked attack")
	assert(not s.finish_attack(command.token),"Attack finished before impact")
	assert(s.resolve_attack(command.token+1).is_empty())
	var calls: Array=[]
	var miss: Dictionary=s.resolve_attack(command.token,func(sides): calls.append(sides); return 1)
	assert(not miss.hit and target.hp==8 and calls==[20])
	assert(s.resolve_attack(command.token).is_empty(),"Impact applied twice")
	assert(s.finish_attack(command.token) and not s.busy and s.selected_id!=actor.id)
	assert(not s.finish_attack(command.token))
	s=fresh(catalog); actor=s.selected(); target=s.state.units[1]
	target.hp=1
	command=s.begin_attack(target.id)
	var hit: Dictionary=s.resolve_attack(command.token,func(sides): return sides)
	assert(hit.hit and hit.damage==8 and hit.killed and target.hp==0 and not target.alive)
	assert(s.state.units[2].hp==8 and s.state.units[2].alive,"Damage leaked to neighbor")
	assert(s.finish_attack(command.token) and s.selected_id!=target.id)
	assert(s.state.phase!="finished")
	s=fresh(catalog); s.state.units[2].alive=false
	command=s.begin_attack(s.state.units[1].id)
	s.resolve_attack(command.token,func(sides): return sides)
	assert(s.finish_attack(command.token) and s.state.phase=="finished")
	assert(not s.end_turn() and s.legal_moves().is_empty())
	s=fresh(catalog); target=s.state.units[1]
	command=s.begin_attack(target.id); target.x+=1
	assert(s.resolve_attack(command.token,func(_sides): assert(false,"Invalid impact consumed RNG"); return 20).is_empty())
	assert(target.hp==8 and s.finish_attack(command.token))
	var bow := Session.new()
	assert(bow.setup(Config.create_session(Config.defaults("validation-field"),catalog),catalog))
	while bow.selected().definition_id!="wood-elf-archer": bow.end_turn()
	var enemy: Dictionary=bow.state.units[-1]
	enemy.x=bow.selected().x+1; enemy.y=bow.selected().y
	assert(not bow.selected().combat.weapon.melee and bow.selected().combat.ranged!=null,"Bow capability was treated as melee")
	print("MELEE_COMMAND_GATE_PASS: invalid targets; budget; wall; locks; exactly-once impact; miss; damage/death; neighbor isolation; turn advance; victory; moved-target cancellation; bow exclusion")

static func stage_view(view) -> void:
	var s=view.controller
	while s.selected_id!=s.state.units[0].id: s.end_turn()
	for i in s.state.units.size():
		var unit: Dictionary=s.state.units[i]
		unit.x=6+i; unit.y=0; unit.hp=1; unit.facing=3
		view.views[unit.id].position=Rules.world(Vector2i(unit.x,unit.y))
	# Pin an explicit native RNG seed whose next die is natural 20; no production override.
	for seed_value in 1000:
		s.random.seed=seed_value
		if s.roll_sided(20)==20: s.random.seed=seed_value; break
	view.refresh()
