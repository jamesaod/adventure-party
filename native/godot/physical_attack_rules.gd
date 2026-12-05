extends RefCounted
## Pure physical rules. Callers supply resolved attack modifiers and active effect IDs.
## No scene nodes, shared animation state, RNG globals or mutation of unit state.
const SECTORS=["FRONT","FRONT-LEFT","REAR-LEFT","REAR","REAR-RIGHT","FRONT-RIGHT"]

static func resolve_hit(raw_roll: int, target_number: float, attack_modifier: float=0, effects: Array=[]) -> Dictionary:
	assert(raw_roll>=1 and raw_roll<=20)
	var result := {"hit":false,"automatic":null,"rawRoll":raw_roll,"attackModifier":attack_modifier,"modifiedRoll":raw_roll+attack_modifier,"targetNumber":target_number}
	# Production's helpless override precedes natural-roll handling, including a 1.
	for effect in ["sleep","held-person","held-undead"]:
		if effects.has(effect):
			result.merge({"hit":true,"automatic":"AUTO HIT — sleeping or held","attackModifier":0,"modifiedRoll":raw_roll,"helpless":true},true)
			return result
	if raw_roll==1 or raw_roll==20:
		result.merge({"hit":raw_roll==20,"automatic":"AUTO HIT" if raw_roll==20 else "AUTO MISS","attackModifier":0,"modifiedRoll":raw_roll},true)
	else:
		result.hit=result.modifiedRoll>=target_number
	return result

static func attack_sector(facing: int, attack_direction: int) -> Dictionary:
	assert(facing>=0 and facing<6 and attack_direction>=0 and attack_direction<6)
	var relative := posmod(attack_direction-facing,6)
	var rear := relative==3
	var flank := relative==2 or relative==4
	return {"label":SECTORS[relative],"relativeIndex":relative,"facing":facing,"attackDirection":attack_direction,"directRear":rear,"rearFlank":flank,"shieldDenied":rear or flank,"dexterityBonusDenied":rear,"rearAttackBonus":2 if rear else 0,"frontProtected":relative in [0,1,5]}

static func damage_expression(entry: Variant, target_size: String) -> String:
	if entry==null: return "1d2"
	var large := target_size in ["large","huge","gargantuan"]
	var primary: String=entry.get("damageL" if large else "damageSM","")
	var secondary: String=entry.get("damageSM" if large else "damageL","")
	return primary if not primary.is_empty() else secondary if not secondary.is_empty() else "1d2"

static func roll_expression(expression: String, die: Callable) -> Dictionary:
	var expr := expression.strip_edges()
	if expr.is_empty(): expr="0"
	var pattern := RegEx.new()
	pattern.compile("(?i)^(\\d+)d(\\d+)([+-]\\d+)?$")
	var matched := pattern.search(expr)
	var total := 0.0
	if matched:
		var count := int(matched.get_string(1))
		var sides := int(matched.get_string(2))
		total=float(matched.get_string(3)) if not matched.get_string(3).is_empty() else 0.0
		for index in count: total+=die.call(sides)
	elif expr.is_valid_float():
		total=float(expr)
		if not is_finite(total): total=0.0
	return {"expression":expr,"total":total}
