extends RefCounted

const VERSION=1

static func capture(fields: Dictionary) -> Dictionary:
	var result=fields.duplicate(true)
	result["profile_version"]=VERSION
	return result

# Unversioned creator saves are version zero. Never migrate a shared roster in place.
static func resolve(input,spec,slots,retired) -> Dictionary:
	if not input is Dictionary:return {}
	var version=input.get("profile_version",0)
	if not (version is int or version is float) or (version!=0 and version!=VERSION):return {}
	if input.get("body","Female") not in ["Male","Female"]:return {}
	var data=input.duplicate(true)
	if not data is Dictionary or data.get("id")!=spec.id or not data.get("gear") is Dictionary or not data.get("colors") is Dictionary: return {}
	for id in retired:
		var slot=retired[id]
		if data.gear.get(slot)==id:data.gear[slot]=spec.slots[slot][0]
	if data.gear.get("Torso")=="Brigandine": data.gear.Torso="Torso"
	if data.gear.get("Legs")=="WatchLegs": data.gear.Legs="Legs"
	for slot in slots:
		if slot in ["Belt","Tassets","Tabard","Helmet","Armor"] and not data.gear.has(slot): data.gear[slot]=""
		if not data.gear.get(slot) in spec.slots[slot]: return {}
	return capture(data)
