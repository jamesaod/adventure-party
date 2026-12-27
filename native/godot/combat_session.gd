extends RefCounted
const Rules=preload("res://movement_rules.gd")
const Ranged=preload("res://ranged_rules.gd")
const Physical=preload("res://physical_attack_rules.gd")
var catalog: Dictionary={}
var state: Dictionary
var field: Dictionary
var selected_id := ""
var busy := false
var turns = preload("res://turn_order.gd").new()
var random := RandomNumberGenerator.new()
var action_token := 0
var pending: Dictionary={}
var last_result := ""
var last_attack_outcome:Dictionary={}
var ai_cost_cache:Dictionary={}
var attack_log=preload("res://combat_attack_log.gd").new()

func setup(snapshot: Dictionary,definitions: Dictionary) -> bool:
	preload("res://encounter_config.gd").ensure_combat_seed(snapshot.config)
	attack_log=preload("res://combat_attack_log.gd").new()
	attack_log.setup(snapshot.config)
	catalog=definitions
	busy=false
	pending={}
	last_result=""
	last_attack_outcome={}
	selected_id=""
	action_token+=1
	turns=preload("res://turn_order.gd").new()
	state=snapshot
	field=snapshot.exploration if snapshot.config.map_id=="exploration" else JSON.parse_string(FileAccess.get_file_as_string("res://generated/old-tollhouse.json" if snapshot.config.map_id=="old-tollhouse" else "res://data/movement-field.json"))
	if snapshot.config.map_id=="authored-field":field=snapshot.config.authored_map.duplicate(true)
	if snapshot.config.map_id=="outdoor-field": field=preload("res://outdoor_field.gd").load_field()
	random.seed=snapshot.config.seed
	for unit in state.units:
		var definition: Dictionary=catalog[unit.definition_id]
		if not definition.get("loadouts",[]).is_empty():
			var roll:=random.randf()*100.0
			var threshold:=0.0
			for option in definition.loadouts:
				threshold+=float(option.weight)
				if roll<threshold:
					definition=option.definition
					unit.loadout_label=option.label
					unit.definition_id=definition.id
					catalog[definition.id]=definition
					break
		unit.combat=definition.combat.duplicate(true)
		unit.morale=int(unit.combat.get("morale",10))
		unit.ai_memory={}
		unit.fleeing=false;unit.fled=false
		unit.height=float(definition.height)
		unit.ranged_capacity=0
		for variant in definition.get("weaponVariants",{}).values():
			if variant.combat.get("ranged")!=null:unit.ranged_capacity=maxi(unit.ranged_capacity,int(variant.combat.ranged.rate))
		unit.move=float(unit.combat.move)
		unit.spent=0.0
		unit.alive=true
		var hp: Dictionary=unit.combat.hp
		match hp.hpMode:
			"fixed": unit.hp=int(hp.fixed)
			"roll": unit.hp=maxi(1,int(Physical.roll_expression(hp.hitDice,roll_sided).total))
			"range": unit.hp=maxi(1,random.randi_range(int(hp.hpRangeMin),int(hp.hpRangeMax))+int(hp.hpRangeModifier))
		unit.max_hp=unit.hp
		unit.ammo=int(unit.combat.ranged.ammo) if unit.combat.get("ranged")!=null else 0
	state.phase="combat-test"
	if not Rules.deploy(field,state.units): return false
	if field.get("id")=="outdoor-field": preload("res://outdoor_field.gd").place_trees(field,state.units,int(snapshot.config.seed))
	for unit in state.units: unit.facing=direction_toward(Vector2i(unit.x,unit.y),Vector2i.ZERO)
	# Deployment/loadouts/HP retain the map stream; initiative and subsequent dice use their own seed.
	random.seed=int(snapshot.config.combat_seed)
	selected_id=turns.start_round(state.units,roll_die)
	return true

static func direction_toward(a: Vector2i,b: Vector2i) -> int:
	var offset := Rules.world(b)-Rules.world(a)
	var best := 0
	var score := -INF
	for i in 6:
		var dot := offset.dot(Rules.world(Rules.DIRS[i]).normalized())
		if dot>score: score=dot; best=i
	return best

func unit_by_id(id: String) -> Dictionary:
	for unit in state.units:
		if unit.id==id: return unit
	return {}

func selected() -> Dictionary: return unit_by_id(selected_id)

func select_at(cell: Vector2i) -> bool:
	if busy or state.phase=="finished": return false
	var unit := selected()
	return not unit.is_empty() and Vector2i(unit.x,unit.y)==cell

func legal_moves() -> Dictionary:
	return {} if selected().is_empty() or busy or state.phase=="finished" else Rules.reachable(field,state.units,selected())

func move_to(cell: Vector2i,authored_path:Array=[]) -> Dictionary:
	if busy or selected().is_empty() or state.phase=="finished": return {}
	var result := Rules.plan(field,state.units,selected_id,cell) if authored_path.is_empty() else validate_ai_path(cell,authored_path)
	if not result.is_empty():
		busy=true
		action_token+=1
		pending={"kind":"move","actor":selected_id,"path":result.path.duplicate(),"next":1,"step":{}}
		result.token=action_token
		result.actor_id=selected_id
	return result

func roll_die() -> int: return roll_sided(10)
func roll_sided(sides: int) -> int: return random.randi_range(1,sides)

func movement_step_valid(token:int,index:int) -> bool:
	if not busy or token!=action_token or pending.get("kind")!="move" or state.phase=="finished":return false
	if index!=pending.next or index<1 or index>=pending.path.size() or selected_id!=pending.actor:return false
	var unit:=unit_by_id(pending.actor)
	if unit.is_empty() or not unit.alive or unit.get("fled",false):return false
	var origin:Vector2i=pending.path[index-1];var destination:Vector2i=pending.path[index]
	if Vector2i(unit.x,unit.y)!=origin or Rules.distance(origin,destination)!=1:return false
	if Rules.blocked(field,state.units,unit,origin,destination):return false
	var cost:=Rules.step_cost(field,unit,origin,destination)
	return is_finite(cost) and cost>0 and unit.spent+cost<=unit.move+0.000001

func begin_movement_step(token:int,index:int) -> Dictionary:
	if not movement_step_valid(token,index) or not pending.step.is_empty() or pending.has("guards"):return {}
	var unit:=unit_by_id(pending.actor)
	pending.step={"index":index,"origin":pending.path[index-1],"destination":pending.path[index],"cost":Rules.step_cost(field,unit,pending.path[index-1],pending.path[index])}
	unit.facing=direction_toward(pending.step.origin,pending.step.destination)
	return pending.step.duplicate()

func commit_movement_step(token:int,index:int) -> bool:
	if not movement_step_valid(token,index) or pending.step.get("index",-1)!=index:return false
	for resolved in pending.step.get("reactions",{}).values():
		if not resolved:return false
	var unit:=unit_by_id(pending.actor)
	# Do not charge a changed water cost for a step already being presented.
	var cost:=Rules.step_cost(field,unit,pending.step.origin,pending.step.destination)
	if not is_equal_approx(cost,float(pending.step.cost)):return false
	preload("res://enemy_policy.gd").observe(self)
	unit.x=pending.step.destination.x;unit.y=pending.step.destination.y
	preload("res://enemy_policy.gd").observe(self)
	unit.spent+=cost;unit.full_move=unit.spent>floor(unit.move/2.0)
	pending.next+=1;pending.step={}
	return true

func abort_movement(token:int) -> bool:
	if not busy or token!=action_token or pending.get("kind")!="move":return false
	var mover:=unit_by_id(pending.actor)
	busy=false;pending={}
	if not mover.is_empty() and not mover.alive:
		var teams:Dictionary={}
		for survivor in state.units:
			if survivor.alive and not survivor.get("fled",false):teams[survivor.team]=true
		if teams.size()<=1:state.phase="finished"
		else:end_turn()
	return true

func finish_movement(token: int) -> bool:
	if not busy or token!=action_token or pending.get("kind")!="move": return false
	if pending.next!=pending.path.size() or not pending.step.is_empty() or pending.has("guards"):return false
	busy=false
	pending={}
	return true

func sees(actor: Dictionary,target: Dictionary) -> bool:
	if not field.has("visibility_polygons"): return true
	return preload("res://production_map.gd").visible(field,Vector2i(actor.x,actor.y),Vector2i(target.x,target.y))

func party_sees(cell: Vector2i) -> bool:
	if not field.has("visibility_polygons"): return true
	for unit in state.units:
		if unit.team=="friendly" and unit.alive and not unit.get("fled",false) and sees(unit,{"x":cell.x,"y":cell.y}): return true
	return false

func can_attack(target: Dictionary) -> bool:
	return attack_legal(selected(),target)

func attack_legal(actor: Dictionary,target: Dictionary) -> bool:
	if busy or state.phase=="finished" or actor.is_empty() or target.is_empty(): return false
	if not sees(actor,target): return false
	if not actor.alive or not target.alive or actor.get("fled",false) or target.get("fled",false): return false
	if actor.team==target.team or actor.full_move or actor.get("fleeing",false): return false
	var a := Vector2i(actor.x,actor.y); var b := Vector2i(target.x,target.y)
	if actor.combat.get("ranged")!=null:
		var band := Ranged.range_band(Rules.distance(a,b),actor.combat.ranged.increment,actor.combat.ranged.maximum)
		return actor.shots_remaining>0 and actor.ammo>0 and band.penalty!=null and Ranged.clear_line(field,a,b)
	if actor.attacks_remaining<=0 or not actor.combat.weapon.melee: return false
	return Rules.distance(a,b)==1 and not (Rules.key(a)+":"+Rules.key(b) in field.edges or Rules.key(b)+":"+Rules.key(a) in field.edges)

func begin_attack(target_id: String) -> Dictionary:
	var target := unit_by_id(target_id)
	if not can_attack(target): return {}
	var actor := selected()
	busy=true
	action_token+=1
	pending={"kind":"attack","actor":actor.id,"target":target.id,"resolved":false,"origin":Vector2i(actor.x,actor.y),"destination":Vector2i(target.x,target.y)}
	actor.facing=direction_toward(pending.origin,pending.destination)
	pending.ranged=actor.combat.get("ranged")!=null
	if pending.ranged: actor.shots_remaining-=1
	else: actor.attacks_remaining-=1
	return {"token":action_token,"actor_id":actor.id,"target_id":target.id}

func prepare_attack_result(token: int, die: Callable=Callable()) -> Dictionary:
	return resolve_attack(token,die,true)

func resolve_attack(token: int, die: Callable=Callable(), prepare_only: bool=false) -> Dictionary:
	if not busy or token!=action_token or pending.get("kind")!="attack" or pending.resolved: return {}
	if not prepare_only:pending.resolved=true
	var actor := unit_by_id(pending.actor); var target := unit_by_id(pending.target)
	if actor.is_empty() or target.is_empty() or not actor.alive or not target.alive or actor.get("fled",false) or target.get("fled",false) or selected_id!=actor.id: return {}
	if Vector2i(actor.x,actor.y)!=pending.origin or Vector2i(target.x,target.y)!=pending.destination: return {}
	if actor.team==target.team or Rules.key(pending.origin)+":"+Rules.key(pending.destination) in field.edges or Rules.key(pending.destination)+":"+Rules.key(pending.origin) in field.edges: return {}
	var outcome: Dictionary=pending.get("outcome",{})
	if outcome.is_empty():
		var roller := die if die.is_valid() else roll_sided
		outcome=roll_physical_attack(actor,target,pending.ranged,pending.origin,pending.destination,roller)
		if outcome.is_empty():return {}
		pending.outcome=outcome
		if pending.ranged:actor.ammo-=1
	if prepare_only:return outcome
	pending.resolved=true
	return apply_physical_result(actor,target,outcome)

func finish_attack(token: int) -> bool:
	if not busy or token!=action_token or pending.get("kind")!="attack" or not pending.resolved: return false
	var ranged: bool=pending.get("ranged",false)
	busy=false
	pending={}
	var teams := {}
	for unit in state.units:
		if unit.alive and not unit.get("fled",false): teams[unit.team]=true
	if teams.size()<=1:
		state.phase="finished"
		last_result+=" • Encounter finished"
		return true
	if (ranged and (selected().shots_remaining<=0 or selected().ammo<=0)) or (not ranged and selected().attacks_remaining<=0):end_turn()
	return true

func end_turn() -> bool:
	if busy or selected_id.is_empty() or state.phase=="finished": return false
	selected_id=turns.advance(state.units,roll_die)
	if selected_id.is_empty(): state.phase="no-active-units"
	else:
		selected().guard=false
		selected().guard_baseline=[]
	return true

func roll_physical_attack(actor:Dictionary,target:Dictionary,ranged:bool,origin:Vector2i,destination:Vector2i,roller:Callable) -> Dictionary:
	var sector := Physical.attack_sector(target.facing,direction_toward(destination,origin))
	var ac: float=target.combat.ac
	if sector.dexterityBonusDenied: ac-=minf(0,target.combat.dexDefense)
	if sector.shieldDenied: ac+=target.combat.shieldBonus
	var unshielded_ac:=clampf(ac+float(target.combat.shieldBonus),-10,10)
	ac=clampf(ac,-10,10)
	var bonus: float=actor.combat.attackBonus+sector.rearAttackBonus
	if ranged:
		var band := Ranged.range_band(Rules.distance(origin,destination),actor.combat.ranged.increment,actor.combat.ranged.maximum)
		if actor.ammo<=0 or band.penalty==null or not Ranged.clear_line(field,origin,destination): return {}
		bonus=actor.combat.ranged.hitBonus+sector.rearAttackBonus+band.penalty
	var outcome = Physical.resolve_hit(roller.call(20),actor.combat.thaco-ac,bonus)
	outcome.computedBonus=bonus
	outcome.ranged=ranged
	outcome.audit={"thaco":actor.combat.thaco,"baseAC":target.combat.ac,"effectiveAC":ac,"distance":Rules.distance(origin,destination),"sector":sector,"targetFacing":target.facing,"loadout":actor.get("loadout_label",""),"targetLoadout":target.get("loadout_label","")}
	# Attribute a shield stop using independently clamped AC, without another roll.
	outcome.shieldBlocked=not outcome.hit and int(outcome.rawRoll)!=1 and not sector.shieldDenied and float(target.combat.shieldBonus)>0 and float(outcome.modifiedRoll)>=float(actor.combat.thaco)-unshielded_ac
	outcome.damage=0
	if outcome.hit:
		var weapon: Dictionary=actor.combat.ranged if ranged else actor.combat.weapon
		var expression := Physical.damage_expression(weapon,target.combat.size)
		outcome.damage=maxi(1,int(Physical.roll_expression(expression,roller).total)+int(actor.combat.ranged.damageBonus if ranged else actor.combat.damageBonus))
	return outcome

func apply_physical_result(actor:Dictionary,target:Dictionary,outcome:Dictionary) -> Dictionary:
	var hp_before:int=target.hp
	if outcome.hit:
		preload("res://ability_recovery.gd").damage(target,int(outcome.damage),str(outcome.get("damage_type","physical")))
	outcome.killed=not target.alive
	outcome.target_id=target.id
	outcome.actor_id=actor.id
	attack_log.record(actor,target,outcome,hp_before,turns.round_number)
	last_attack_outcome=outcome.duplicate()
	last_result="%s → %s: %s" % [actor.combat.name,target.combat.name,("%d damage%s" % [outcome.damage," — defeated" if outcome.killed else ""]) if outcome.hit else "miss"]
	return outcome


func prepare_leaving_attacks(token:int,index:int) -> Array:
	if not movement_step_valid(token,index) or pending.step.get("index",-1)!=index:return []
	if pending.step.has("reactions"):return pending.step.reactions.keys()
	var ids:Array=[];var mover:=unit_by_id(pending.actor)
	for attacker in state.units:
		if preload("res://reaction_rules.gd").eligible(field,attacker,mover,pending.step.destination):ids.append(attacker.id)
	ids.sort()
	pending.step.reactions={}
	for id in ids:pending.step.reactions[id]=false
	return ids

func resolve_leaving_attack(token:int,index:int,id:String,die:Callable=Callable()) -> Dictionary:
	if not busy or token!=action_token or pending.get("kind")!="move" or pending.step.get("index",-1)!=index:return {}
	var reactions:Dictionary=pending.step.get("reactions",{})
	if not reactions.has(id) or reactions[id]:return {}
	reactions[id]=true
	var mover:=unit_by_id(pending.actor);var attacker:=unit_by_id(id)
	if mover.is_empty() or attacker.is_empty() or not mover.alive or mover.get("fled",false):return {}
	if not preload("res://reaction_rules.gd").eligible(field,attacker,mover,pending.step.destination):return {}
	attacker.facing=direction_toward(Vector2i(attacker.x,attacker.y),Vector2i(mover.x,mover.y))
	var outcome:=roll_physical_attack(attacker,mover,false,Vector2i(attacker.x,attacker.y),Vector2i(mover.x,mover.y),die if die.is_valid() else roll_sided)
	return apply_physical_result(attacker,mover,outcome)

func melee_reach(a:Dictionary,b:Dictionary) -> bool:
	var origin=Vector2i(a.x,a.y);var target=Vector2i(b.x,b.y)
	return Rules.distance(origin,target)<=maxi(1,int(a.combat.get("meleeRange",1))) and not (Rules.key(origin)+":"+Rules.key(target) in field.edges or Rules.key(target)+":"+Rules.key(origin) in field.edges)

func can_guard(automatic:bool=false) -> bool:
	var unit:=selected()
	if busy or state.phase=="finished" or unit.is_empty() or not unit.alive or unit.get("fled",false) or unit.get("fleeing",false):return false
	# Native equipment switching is not yet available: require an actual melee weapon.
	if not unit.combat.weapon.melee or unit.combat.get("ranged")!=null:return false
	return (automatic and unit.team=="hostile") or (unit.team=="friendly" and unit.spent==0 and not unit.full_move)

func choose_guard(automatic:bool=false) -> bool:
	if not can_guard(automatic):return false
	var unit:=selected();unit.guard=true;unit.guard_baseline=[]
	for enemy in state.units:
		if enemy.team!=unit.team and enemy.alive and not enemy.get("fled",false) and melee_reach(unit,enemy):unit.guard_baseline.append(enemy.id)
	last_result=unit.combat.name+" guards — only newly entering enemies trigger an attack."
	return end_turn()

func guard_eligible(guarder:Dictionary,mover:Dictionary) -> bool:
	return not guarder.is_empty() and guarder.get("guard",false) and guarder.alive and not guarder.get("fled",false) and not guarder.get("fleeing",false) and mover.alive and not mover.get("fled",false) and guarder.team!=mover.team and guarder.combat.weapon.melee and not mover.id in guarder.get("guard_baseline",[]) and melee_reach(guarder,mover)

func prepare_guard_attacks(token:int,index:int) -> Array:
	if not busy or token!=action_token or pending.get("kind")!="move" or pending.next!=index+1 or not pending.step.is_empty():return []
	if pending.has("guards"):return pending.guards.keys()
	var mover:=unit_by_id(pending.actor);var friendly:Array=[];var hostile:Array=[]
	for guarder in state.units:
		if guard_eligible(guarder,mover):
			if guarder.team=="friendly":friendly.append(guarder.id)
			else:hostile.append(guarder.id)
	friendly.sort();hostile.sort()
	# Browser maybeTriggerPlayerGuard selects one player guard; MOB guards resolve in ID order.
	var ids:Array=[]
	if not friendly.is_empty():ids.append(friendly[0])
	ids.append_array(hostile)
	if ids.is_empty():return []
	pending.guards={};pending.guard_index=index
	for id in ids:pending.guards[id]="queued"
	return ids

func begin_guard_attack(token:int,index:int,id:String) -> bool:
	if not busy or token!=action_token or pending.get("kind")!="move" or pending.get("guard_index",-1)!=index or pending.get("guards",{}).get(id)!="queued":return false
	var guarder:=unit_by_id(id);var mover:=unit_by_id(pending.actor)
	if not guard_eligible(guarder,mover):pending.guards[id]="done";return false
	guarder.guard=false;guarder.guard_baseline=[]
	guarder.facing=direction_toward(Vector2i(guarder.x,guarder.y),Vector2i(mover.x,mover.y))
	pending.guards[id]="started"
	return true

func resolve_guard_attack(token:int,index:int,id:String,die:Callable=Callable()) -> Dictionary:
	if not busy or token!=action_token or pending.get("kind")!="move" or pending.get("guard_index",-1)!=index or pending.get("guards",{}).get(id)!="started":return {}
	pending.guards[id]="done"
	var guarder:=unit_by_id(id);var mover:=unit_by_id(pending.actor)
	if not guarder.alive or not mover.alive or mover.get("fled",false) or guarder.get("fled",false) or not melee_reach(guarder,mover):return {}
	return apply_physical_result(guarder,mover,roll_physical_attack(guarder,mover,false,Vector2i(guarder.x,guarder.y),Vector2i(mover.x,mover.y),die if die.is_valid() else roll_sided))

func finish_guard_attacks(token:int,index:int) -> bool:
	if not busy or token!=action_token or pending.get("kind")!="move" or pending.get("guard_index",-1)!=index:return false
	for status in pending.guards.values():
		if status!="done":return false
	pending.erase("guards");pending.erase("guard_index")
	return true

func can_switch_weapon(item: String) -> bool:
	var unit:=selected()
	if busy or unit.is_empty() or not unit.alive or unit.get("fled",false) or state.phase=="finished":return false
	if item==unit.combat.weapon.item:return false
	if not catalog[unit.definition_id].get("weaponVariants",{}).has(item):return false
	for row in unit.combat.inventory:
		if row.catalogItemId==item and row.equippable and row.qty>0 and not row.get("broken",false) and not row.get("destroyed",false):return true
	return false

func switch_weapon(item: String) -> bool:
	if not can_switch_weapon(item):return false
	var unit:=selected()
	var next: Dictionary=catalog[unit.definition_id].weaponVariants[item].combat.duplicate(true)
	# Only equipment-derived fields change. Keep the live inventory quantities,
	# HP, ammunition, position, movement and both spent attack budgets.
	for row in next.inventory:
		for owned in unit.combat.inventory:
			if owned.catalogItemId==row.catalogItemId:row.qty=owned.qty
		if row.type=="Ammo":row.qty=unit.ammo
	unit.combat=next
	unit.move=float(next.move)
	last_result=unit.combat.name+" equips "+unit.combat.weapon.name
	return true

# An AI-selected safe route must not be replaced by the shortest click route.
func validate_ai_path(cell:Vector2i,path:Array) -> Dictionary:
	var unit:=selected()
	if path.size()<2 or path[0]!=Vector2i(unit.x,unit.y) or path[-1]!=cell:return {}
	var cost:=0.0
	for i in range(1,path.size()):
		if Rules.distance(path[i-1],path[i])!=1 or Rules.blocked(field,state.units,unit,path[i-1],path[i]):return {}
		cost+=Rules.step_cost(field,unit,path[i-1],path[i])
	if not is_finite(cost) or cost>unit.move-unit.spent:return {}
	return {"path":path.duplicate(),"cost":cost,"p":cell}

func escape_selected() -> bool:
	var unit:=selected()
	if busy or unit.is_empty() or not unit.get("fleeing",false) or unit.move-unit.spent<1:return false
	var p:=Vector2i(unit.x,unit.y)
	if not Rules.DIRS.any(func(d):return not Rules.inside(field,p+d)):return false
	unit.spent+=1;unit.fled=true;unit.guard=false
	last_result=unit.combat.name+" flees the battlefield"
	var teams:Dictionary={}
	for survivor in state.units:
		if survivor.alive and not survivor.get("fled",false):teams[survivor.team]=true
	if teams.size()<=1:state.phase="finished"
	else:end_turn()
	return true

# Original setMoraleFleeing state/effect contract. No invented orc/elf casualty
# trigger: the browser only automatically rolls group morale for Kobolds.
func set_morale_fleeing(unit:Dictionary,fleeing:bool) -> void:
	unit.fleeing=fleeing
	var effects:Array=unit.get("effects",[]).filter(func(e):return (e.get("id","") if e is Dictionary else e)!="morale-panic")
	if fleeing:
		effects.append({"id":"morale-panic","name":"PANIC!","kind":"debuff","detail":"Morale broken — fleeing"})
		unit.guard=false;unit.guard_baseline=[]
	unit.effects=effects
