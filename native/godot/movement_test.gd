extends RefCounted
const Rules=preload("res://movement_rules.gd")
static func run() -> void:
	var map: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/movement-field.json"))
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/movement-fixtures.json"))
	for threshold in data.thresholds:
		var cost := Rules.wading(threshold.ratio*2,2)
		assert(is_inf(cost) if threshold.cost == null else is_equal_approx(cost,threshold.cost), "Water threshold differs")
	var compared := 0
	for fixture in data.fixtures:
		var units: Array=fixture.units.duplicate(true)
		var actual := Rules.reachable(map,units,units[0])
		assert(actual.size()==fixture.expected.size(),fixture.name+" legal destinations differ")
		for expected in fixture.expected:
			assert(actual.has(expected.key),fixture.name+" missing "+expected.key)
			assert(is_equal_approx(actual[expected.key].cost,expected.cost),"Movement cost mismatch")
			var route: Array=actual[expected.key].path
			assert(route.size()==expected.path.size(),"Route length mismatch")
			for i in route.size(): assert(route[i]==Vector2i(expected.path[i][0],expected.path[i][1]),"Route differs from production")
			var copy: Array=fixture.units.duplicate(true)
			if route.size()>1:
				var moved := Rules.plan(map,copy,"a",route[-1])
				assert(not moved.is_empty())
				assert(copy==fixture.units,"Route planning mutated state")
				assert(is_equal_approx(moved.cost,expected.cost))
			compared+=1
		var snapshot := units.duplicate(true)
		assert(Rules.plan(map,units,"a",Vector2i(999,999)).is_empty())
		assert(units==snapshot,"Rejected command mutated state")
	for fixture in data.deployments:
		var units: Array=[]
		for side in 2:
			for i in int(fixture.counts[side]): units.append({"team":"friendly" if side==0 else "hostile"})
		assert(Rules.deploy(map,units))
		for i in units.size(): assert(Vector2i(units[i].x,units[i].y)==Vector2i(fixture.positions[i][0],fixture.positions[i][1]),"Deployment differs from WebGL")
	for p in Rules.disk(Vector2i.ZERO,17): assert(Rules.from_world(Rules.world(p))==p,"Picking coordinate roundtrip")
	print("MOVEMENT_GATE_PASS: ",compared," legal cells, costs, routes and command outcomes; 3 deployment rosters; all hex picking roundtrips")
