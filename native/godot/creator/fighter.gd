extends RefCounted

const ID = "rowan-fighter"
const LEVEL = 10

static func definition() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://creator/fighter_clips.json"))
	var saves = {"death":8,"wand":10,"poly":9,"breath":9,"spell":11}
	var weapon = {"name":"Long sword","item":"longsword-1","visual":"longsword-1","melee":true,"damageSM":"1d8","damageL":"1d12"}
	var combat = {
		"name":"Rowan","raceId":"human","classId":"fighter","level":LEVEL,
		"ac":3,"thaco":11,"move":9,"size":"medium","dexDefense":0,"shieldBonus":0,
		"attackBonus":0,"damageBonus":0,"morale":16,"intelligence":12,"saves":saves,
		"hp":{"hpMode":"fixed","fixed":58,"hitDice":"9d10+3","magicResistance":0},
		"attackBudget":{"kind":"fighter","level":LEVEL,"specialized":false},
		"actionSlots":{"idle":"idle","move":"move","attack":"dual-wield"},
		"weapon":weapon,"ranged":null,"loadoutPolicy":"fixed-imported-appearance",
		"behavior":{"target":"nearest-visible","style":"adaptive","memory":true,"retreat":true},
		"inventory":[
			{"name":"Long sword","type":"Weapon","slot":"weapon","catalogItemId":"longsword-1","weaponPoseProfileId":"dual-wield","equipped":true,"startingLocation":"main-hand","qty":1},
			{"name":"Short sword","type":"Weapon","slot":"offhand","catalogItemId":"shortsword-1","equipped":true,"startingLocation":"off-hand","qty":1},
			{"name":"Plate mail","type":"Armor","slot":"armor","baseArmorClass":3,"equipped":true,"qty":1}
		]
	}
	data.merge({"id":ID,"name":"Rowan · Level 10 Fighter","combat":combat,"height":1.6256,
		"movement":9,"modelUpAxis":"Y","equipment_root":"res://creator/","weaponVariants":{},
		"combat_scene":"res://creator/rowan_fighter.glb",
		"bindBounds":{"min":[-0.94,0.002,-0.2],"size":[1.88,1.84896,0.4]}})
	return data

