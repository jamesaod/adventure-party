extends RefCounted
const Rules=preload("res://physical_attack_rules.gd")
static func run() -> void:
	var fixtures: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/physical-attack-fixtures.json"))
	for item in fixtures.hits:
		assert(JSON.parse_string(JSON.stringify(Rules.resolve_hit(item.roll,item.target,item.modifier,item.effects)))==item.expected,"Physical hit differs from browser: "+str(item)+" actual="+str(Rules.resolve_hit(item.roll,item.target,item.modifier,item.effects)))
	for item in fixtures.sectors:
		assert(JSON.parse_string(JSON.stringify(Rules.attack_sector(item.facing,item.direction)))==item.expected,"Facing sector differs from browser")
	for item in fixtures.damage:
		assert(Rules.damage_expression(item.entry,item.size)==item.expected,"Size damage differs from browser")
	for item in fixtures.dice:
		var calls: Array=[]
		var die := func(sides: int):
			calls.append(sides)
			return 1+floori(item.fraction*sides)
		assert(JSON.parse_string(JSON.stringify(Rules.roll_expression(item.expression,die)))==item.expected,"Damage roll differs from browser")
		assert(JSON.parse_string(JSON.stringify(calls))==item.sides,"Wrong number or size of dice consumed")
	# Rules must not rewrite an actor's conditions or retain the previous actor's result.
	var effects: Array=["sleep"]
	var asleep := Rules.resolve_hit(1,30,0,effects)
	assert(effects==["sleep"])
	var awake := Rules.resolve_hit(1,30,0,[])
	assert(asleep.hit and not awake.hit)
	awake.hit=true
	assert(not Rules.resolve_hit(1,30,0,[]).hit)
	print("PHYSICAL_RULES_GATE_PASS: ",fixtures.hits.size()," hit cases; all 36 facing sectors; size damage; injected dice; isolated results")
