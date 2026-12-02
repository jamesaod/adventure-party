extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var Map=load("res://production_map.gd"); var Move=load("res://movement_rules.gd")
	var field: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/old-tollhouse.json"))
	var fixture: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/map-fixtures.json"))
	var checks:=0; var route_checks:=0
	for a in fixture.legal:
		var first:=Vector2i(int(a[0]),int(a[1])); var id: String=Move.key(first)
		for i in fixture.legal.size():
			var b: Array=fixture.legal[i]; var second:=Vector2i(int(b[0]),int(b[1]))
			assert(Map.visible(field,first,second)==(fixture.visibility[id][i]=="1"),"Visibility mismatch "+id+" -> "+Move.key(second))
			assert(Map.projectile_clear(field,first,second)==(fixture.projectiles[id][i]=="1"),"Projectile mismatch "+id+" -> "+Move.key(second))
			checks+=1
		var unit: Dictionary={"id":"probe","x":first.x,"y":first.y,"height":1.8,"move":9.0,"spent":0.0}
		var actual: Dictionary=Move.reachable(field,[unit],unit)
		assert(actual.size()==fixture.routes[id].size(),"Route count "+id)
		for target in fixture.routes[id]:
			assert(actual.has(target) and actual[target].cost==fixture.routes[id][target],"Route cost "+id+" -> "+target)
			route_checks+=1
	var units: Array=[]
	for i in 48: units.append({"id":str(i),"team":"friendly" if i<24 else "hostile","alive":true})
	assert(Map.deploy(field,units))
	var occupied: Dictionary={}
	for unit in units:
		var id: String=Move.key(Vector2i(unit.x,unit.y)); assert(not occupied.has(id) and not id in field.blocked); occupied[id]=true
	print("PRODUCTION_MAP_GATE_PASS: ",checks," sight/projectile pairs; ",route_checks," movement costs; 48 unique legal deployments")
	quit()
