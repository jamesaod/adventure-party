extends RefCounted
const Turns=preload("res://turn_order.gd")
const Session=preload("res://combat_session.gd")
static func run(catalog: Dictionary) -> void:
	var fixtures: Array=JSON.parse_string(FileAccess.get_file_as_string("res://generated/initiative-fixtures.json"))
	for fixture in fixtures:
		var tape: Array=fixture.dice.duplicate()
		var actual := Turns.roll_units(fixture.units,func(): return tape.pop_front())
		assert(actual==fixture.expected,"Base initiative differs from browser")
	var units: Array=[{"id":"a","alive":true,"spent":4},{"id":"b","alive":true,"spent":3}]
	var owner := Turns.new()
	assert(owner.start_round(units,func(): return 5)=="a")
	assert(units[0].spent==0 and units[1].spent==0)
	units[0].spent=2
	assert(owner.advance(units,func(): return 5)=="b")
	assert(units[0].spent==2,"Movement reset before round boundary")
	assert(owner.advance(units,func(): return 5)=="a" and owner.round_number==2)
	assert(units[0].spent==0)
	units[1].alive=false
	assert(owner.advance(units,func(): return 5)=="a")
	units[0].fled=true
	assert(owner.advance(units,func(): return 5).is_empty())
	var snapshot := preload("res://encounter_config.gd").create_session(preload("res://encounter_config.gd").defaults("validation-field"),catalog)
	var session := Session.new()
	assert(session.setup(snapshot,catalog))
	var active := session.selected_id
	for unit in snapshot.units:
		if unit.id!=active: assert(not session.select_at(Vector2i(unit.x,unit.y)))
	var destination: Vector2i
	for cell in session.legal_moves().values():
		if cell.path.size()==2: destination=cell.p; break
	var command := session.move_to(destination)
	assert(not command.is_empty() and session.busy)
	assert(not session.end_turn())
	assert(not session.finish_movement(command.token+1),"Stale completion unlocked turn")
	assert(session.selected_id==active)
	for i in range(1,command.path.size()):
		assert(not session.begin_movement_step(command.token,i).is_empty())
		assert(session.commit_movement_step(command.token,i))
	assert(session.finish_movement(command.token))
	assert(not session.finish_movement(command.token),"Duplicate completion accepted")
	assert(session.end_turn() and session.selected_id!=active)
	print("TURN_GATE_PASS: browser initiative fixtures; ties; dead/fled skipping; round reset; inactive commands; busy/stale completion guards")
