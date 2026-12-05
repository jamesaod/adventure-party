extends RefCounted
## Base initiative owner. Roll provider is injectable for browser parity tests.
var round_number := 0
var order: Array = []
var index := 0
var rolls: Array = []

static func roll_units(units: Array, die: Callable) -> Array:
	var result: Array=[]
	for unit in units:
		if not unit.get("alive",true) or unit.get("fled",false): continue
		result.append({"id":unit.id,"roll":die.call(),"tie":die.call()})
	result.sort_custom(func(a,b):
		if a.roll!=b.roll: return a.roll<b.roll
		if a.tie!=b.tie: return a.tie<b.tie
		return a.id<b.id)
	return result

func start_round(units: Array,die: Callable) -> String:
	if round_number>0:
		for unit in units:preload("res://ability_recovery.gd").advance(unit,1.0)
	round_number+=1
	for unit in units:
		unit.spent=0.0
		unit.full_move=false
		unit.attacks_remaining=preload("res://attack_budget.gd").melee(unit.get("combat",{}),round_number)
		unit.shots_remaining=maxi(int(unit.get("ranged_capacity",0)),int(unit.combat.ranged.rate) if unit.get("combat",{}).get("ranged")!=null else 0)
	rolls=roll_units(units,die)
	order=rolls.map(func(entry): return entry.id)
	index=0
	return current(units)

func current(units: Array) -> String:
	while index<order.size():
		for unit in units:
			if unit.id==order[index] and unit.get("alive",true) and not unit.get("fled",false): return unit.id
		index+=1
	return ""

func advance(units: Array,die: Callable) -> String:
	index+=1
	var id := current(units)
	return start_round(units,die) if id.is_empty() else id
