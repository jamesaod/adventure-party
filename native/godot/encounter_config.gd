extends RefCounted
## Serializable setup data, independent of scenes, actors and rendering resources.
const VERSION := 1
const MAX_UNITS := 48

static func integer_value(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value))

static func defaults(map_id: String = "outdoor-field") -> Dictionary:
	return {"version": VERSION, "seed": 8276, "map_id": map_id, "groups": [{"unit_id": "wood-elf-archer", "team": "friendly", "count": 2}, {"unit_id": "orc-warrior", "team": "hostile", "count": 2}]}

static func validate(config: Dictionary, catalog: Dictionary) -> String:
	if config.get("version") != VERSION: return "Unsupported encounter version."
	if not config.get("map_id") in ["validation-field","old-tollhouse","outdoor-field"]: return "This battlefield is not available yet."
	if not integer_value(config.get("seed")) or config.seed < 0: return "Seed must be a nonnegative integer."
	if not config.get("groups") is Array: return "Missing unit groups."
	var total := 0
	var teams := {}
	for group in config.groups:
		if not group is Dictionary: return "Invalid unit group."
		if not catalog.has(group.get("unit_id", "")): return "Unknown unit type."
		if not group.get("team") in ["friendly", "hostile"]: return "Choose Friendly or Hostile."
		if not integer_value(group.get("count")) or group.count < 1 or group.count > MAX_UNITS: return "Each group needs 1–48 units."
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
	return {"config": config.duplicate(true), "units": units, "phase": "preview"}
