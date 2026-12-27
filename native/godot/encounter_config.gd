extends RefCounted
## Serializable setup data, independent of scenes, actors and rendering resources.
const VERSION := 1
const MAX_UNITS := 48
static var last_combat_seed: int = -1

static func fresh_combat_seed() -> int:
	var entropy:=Crypto.new().generate_random_bytes(4)
	var value:int=entropy.decode_u32(0)&0x7fffffff
	if value==last_combat_seed:value=(value+1)&0x7fffffff
	last_combat_seed=value
	return value

static func ensure_combat_seed(config:Dictionary)->void:
	if config.get("combat_seed")==null:config.combat_seed=fresh_combat_seed()


static func integer_value(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value))

static func defaults(map_id: String = "outdoor-field") -> Dictionary:
	return {"version": VERSION, "seed": 8276, "map_id": map_id, "groups": [{"unit_id": "wood-elf-archer", "team": "friendly", "count": 2}, {"unit_id": "orc-warrior", "team": "hostile", "count": 2}]}

static func validate(config: Dictionary, catalog: Dictionary) -> String:
	if config.get("version") != VERSION: return "Unsupported encounter version."
	if not config.get("map_id") in ["validation-field","exploration","old-tollhouse","outdoor-field","authored-field"]: return "This battlefield is not available yet."
	if config.map_id=="authored-field" and (not config.get("authored_map") is Dictionary or not FileAccess.file_exists(config.authored_map.get("scene",""))):return "Bake the editor map first."
	if not integer_value(config.get("seed")) or config.seed < 0: return "Seed must be a nonnegative integer."
	if config.get("combat_seed")!=null and (not integer_value(config.combat_seed) or config.combat_seed<0 or config.combat_seed>2147483647):return "Combat seed must be an integer from 0 to 2147483647."
	if not config.get("groups") is Array: return "Missing unit groups."
	var total := 0
	var teams := {}
	for group in config.groups:
		if not group is Dictionary: return "Invalid unit group."
		if not catalog.has(group.get("unit_id", "")): return "Unknown unit type."
		if not group.get("team") in ["friendly", "hostile"]: return "Choose Friendly or Hostile."
		if not integer_value(group.get("count")) or group.count < 1 or group.count > MAX_UNITS: return "Each group needs 1-48 units."
		total += group.count
		teams[group.team] = true
	if total > MAX_UNITS: return "This native test currently supports up to 48 units."
	if teams.size() != 2: return "Add at least one Friendly and one Hostile group."
	return ""

static func create_session(config: Dictionary, catalog: Dictionary) -> Dictionary:
	assert(validate(config, catalog).is_empty())
	var units: Array = []
	var counts := {"friendly": 0, "hostile": 0}
	for group in config.groups:
		for i in int(group.count):
			var index: int = counts[group.team]
			units.append({"id": "unit-%04d" % units.size(), "definition_id": group.unit_id, "team": group.team, "deployment_index": index})
			counts[group.team] += 1
	var resolved:=config.duplicate(true)
	ensure_combat_seed(resolved)
	return {"config": resolved, "units": units, "phase": "preview"}
