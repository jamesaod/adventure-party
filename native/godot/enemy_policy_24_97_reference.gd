extends RefCounted
const Move=preload("res://movement_rules.gd")
const Reaction=preload("res://reaction_rules.gd")
# Native single-hex adapters for r220-mob-hazard-awareness.js and
# combat-elven-archer-ai.js. See docs/NATIVE_AUTHORED_AI.md for source scope.
static func position(unit:Dictionary) -> Vector2i:return Vector2i(unit.x,unit.y)
static func at(unit:Dictionary,p:Vector2i) -> Dictionary:
	var proxy:=unit.duplicate();proxy.x=p.x;proxy.y=p.y;return proxy
static func memory_lifetime(intelligence:int) -> int:
	if intelligence<=1:return 0
	if intelligence<=4:return 1
	if intelligence<=7:return 2
	if intelligence<=10:return 3
	if intelligence<=14:return 4
	return 6
static func opponents(session,unit:Dictionary) -> Array:
	return session.state.units.filter(func(e):return e.alive and not e.get("fled",false) and e.team!=unit.team)
static func known_targets(session,unit:Dictionary) -> Array:
	if not unit.has("ai_memory"):unit.ai_memory={}
	var entries:Array=[]
	var round_number:int=session.turns.round_number
	var lifetime:=memory_lifetime(int(unit.combat.get("intelligence",10)))
	for target in opponents(session,unit):
		if session.sees(unit,target):
			unit.ai_memory[target.id]={"x":target.x,"y":target.y,"lastSeenRound":round_number}
			entries.append({"target":target,"p":position(target),"visible":true,"confidence":1.0})
		elif unit.ai_memory.has(target.id):
			var record:Dictionary=unit.ai_memory[target.id]
			var age:=maxi(0,round_number-int(record.lastSeenRound))
			if lifetime<=0 or age>lifetime:unit.ai_memory.erase(target.id)
			else:entries.append({"target":target,"p":position(record),"visible":false,"confidence":clampf(1.0-float(age)/(lifetime+1),0.1,1.0)})
	entries.sort_custom(func(a,b):
		if a.visible!=b.visible:return a.visible
		if a.confidence!=b.confidence:return a.confidence>b.confidence
		var da:=Move.distance(position(unit),a.p);var db:=Move.distance(position(unit),b.p)
		return da<db if da!=db else str(a.target.id)<str(b.target.id))
	return entries
static func threatened(session,unit:Dictionary,p:Vector2i,enemies:Array) -> bool:
	for enemy in enemies:
		# Same eligibility as leaving-hex attacks, but without a destination.
		for d in Move.DIRS:
			if Reaction.eligible(session.field,enemy,at(unit,p),p+d):return true
	return false
static func reaction_cost(session,unit:Dictionary,a:Vector2i,b:Vector2i,enemies:Array) -> float:
	var cost:=0.0
	for enemy in enemies:
		if session.sees(unit,enemy) and Reaction.eligible(session.field,enemy,at(unit,a),b):cost+=1000.0
	return cost
static func average(expression:String) -> float:
	var regex:=RegEx.new();regex.compile("^(\\d+)d(\\d+)([+-]\\d+)?$")
	var match_=regex.search(expression)
	if match_:return float(match_.get_string(1))*(float(match_.get_string(2))+1.0)/2.0+float(match_.get_string(3))
	return float(expression) if expression.is_valid_float() else 0.0
static func weapon_choice(session,unit:Dictionary,enemies:Array) -> String:
	# adventure-party.js selectCombatAiWeapon / bestCombatWeapon.
	var prefer_ranged:bool=unit.combat.get("behavior",{}).get("style","adaptive")!="melee" and not enemies.any(func(e):return session.melee_reach(unit,e))
	var choices:Array=[]
	var current:String=unit.combat.weapon.item
	var variants:Dictionary=session.catalog[unit.definition_id].get("weaponVariants",{})
	choices.append({"item":current,"combat":unit.combat})
	for item in variants:
		if session.can_switch_weapon(item):choices.append({"item":item,"combat":variants[item].combat})
	var ranged:Array=choices.filter(func(c):return c.combat.get("ranged")!=null and unit.ammo>0)
	var melee:Array=choices.filter(func(c):return c.combat.get("ranged")==null)
	choices=ranged if prefer_ranged and not ranged.is_empty() else melee
	var best:=current;var score:float=-INF
	for choice in choices:
		var c:Dictionary=choice.combat
		var weapon:Dictionary=c.ranged if c.get("ranged")!=null else c.weapon
		# Racial modifiers are not item-enchantment scoring bonuses.
		var value:=average(str(weapon.get("damageSM","")))
		for row in unit.combat.inventory:
			if row.get("catalogItemId","")==choice.item:value+=float(row.get("magicDamageBonus",row.get("damageBonus",0)))+float(row.get("magicHitBonus",row.get("hitBonus",0)))*0.5
		if value>score or (is_equal_approx(value,score) and choice.item==current):best=choice.item;score=value
	return best
static func is_elven_bow(session,unit:Dictionary) -> bool:
	if unit.combat.get("raceId","")!="elf":return false
	if unit.combat.get("ranged")!=null and str(unit.combat.ranged.catalogId).begins_with("bow-"):return true
	for variant in session.catalog[unit.definition_id].get("weaponVariants",{}).values():
		if variant.combat.get("ranged")!=null and str(variant.combat.ranged.catalogId).begins_with("bow-"):return true
	return false
static func firing(session,unit:Dictionary,p:Vector2i,target:Dictionary) -> bool:
	var proxy:=at(unit,p);proxy.full_move=false;proxy.shots_remaining=1
	return session.attack_legal(proxy,target)
static func archer_score(session,unit:Dictionary,p:Vector2i,enemies:Array) -> float:
	var short_range:=maxi(1,int(unit.combat.ranged.increment))
	var medium:=mini(short_range*2,int(unit.combat.ranged.maximum))
	var gap:=INF;var pressure:=0.0
	for enemy in enemies:
		var distance:=Move.distance(p,position(enemy))
		gap=minf(gap,maxf(0,maxf(short_range+1-distance,distance-medium))+(0 if firing(session,unit,p,enemy) else 3))
		if enemy.combat.get("ranged")==null and not enemy.get("fleeing",false) and not enemy.get("effects",[]).any(func(e):return (e.get("id","") if e is Dictionary else e) in ["sleep","unconscious","stunned"]):pressure=maxf(pressure,short_range+1-distance)
	return gap+pressure*2
static func hit_chance(session,unit:Dictionary,target:Dictionary) -> float:
	var hits:=0
	for roll in range(1,21):
		var outcome:Dictionary=session.roll_physical_attack(unit,target,true,position(unit),position(target),func(_sides):return roll)
		if outcome.get("hit",false):hits+=1
	return float(hits)/20.0
static func ranged_target(session,unit:Dictionary,enemies:Array) -> Dictionary:
	var candidates:Array=[]
	var elf:=is_elven_bow(session,unit)
	for enemy in enemies:
		if session.can_attack(enemy):candidates.append({"target":enemy,"chance":hit_chance(session,unit,enemy) if elf else 0.0,"distance":Move.distance(position(unit),position(enemy))})
	candidates.sort_custom(func(a,b):
		if elf and a.chance!=b.chance:return a.chance>b.chance
		if not elf and unit.combat.get("behavior",{}).get("target")=="weakest-visible" and a.target.hp!=b.target.hp:return a.target.hp<b.target.hp
		if a.distance!=b.distance:return a.distance<b.distance
		if a.target.hp!=b.target.hp:return a.target.hp<b.target.hp
		return str(a.target.id)<str(b.target.id))
	return candidates[0].target if not candidates.is_empty() else {}
static func search(session,unit:Dictionary,enemies:Array,goal:Callable,budget:float=INF,archer:bool=false,score:Callable=Callable(),heuristic:Callable=Callable()) -> Array:
	# Stable Dijkstra ordering and source iteration bounds. The source archer
	# search uses water cost; the R220 search additionally prices reactions.
	var start:=position(unit)
	var queue:Array=[{"p":start,"steps":0.0,"cost":0.0,"priority":0.0,"order":0,"path":[start]}]
	var seen:Dictionary={Move.key(start):0.0}
	var best:Array=[start];var best_score:float=score.call(start) if score.is_valid() else INF
	var best_steps:=0.0
	var sequence:=0
	var seen_steps:Dictionary={Move.key(start):0.0}
	var cursor:=0
	while (cursor<queue.size() if archer else not queue.is_empty()) and cursor<(4096 if archer else 6000):
		var cur:Dictionary
		if archer:
			var first:=cursor
			for j in range(cursor+1,queue.size()):
				if queue[j].cost<queue[first].cost:first=j
			var temp=queue[cursor];queue[cursor]=queue[first];queue[first]=temp
			cur=queue[cursor];cursor+=1
		else:
			queue.sort_custom(func(a,b):
				if not score.is_valid() and a.priority!=b.priority:return a.priority<b.priority
				if a.cost!=b.cost:return a.cost<b.cost
				return a.steps<b.steps if a.steps!=b.steps else a.order<b.order)
			cur=queue.pop_front();cursor+=1
		if cur.cost>seen.get(Move.key(cur.p),INF)+0.000000001:continue
		if goal.is_valid() and goal.call(cur.p):return cur.path
		if score.is_valid():
			var value:float=score.call(cur.p)+(0.0 if archer else float(cur.cost))
			if value<best_score-0.000000001 or (not archer and absf(value-best_score)<=0.000000001 and cur.steps<best_steps):best=cur.path;best_score=value;best_steps=cur.steps
			if archer and value==0:return best
		if cur.steps>=budget:continue
		for dir in Move.DIRS:
			var next:Vector2i=cur.p+dir
			if Move.blocked(session.field,session.state.units,unit,cur.p,next):continue
			var water:=step_cost(session,unit,cur.p,next)
			var steps:float=cur.steps+water
			if not is_finite(steps) or steps>budget:continue
			var risk:=reaction_cost(session,unit,cur.p,next,enemies)
			if archer and (risk>0 or threatened(session,unit,next,enemies)):continue
			var cost:float=cur.cost+water+risk
			var id:=Move.key(next)
			if cost>seen.get(id,INF)+0.000000001 or (absf(cost-seen.get(id,INF))<=0.000000001 and steps>=seen_steps.get(id,INF)):continue
			seen[id]=cost;seen_steps[id]=steps
			sequence+=1
			var path:Array=cur.path.duplicate();path.append(next)
			queue.append({"p":next,"steps":steps,"cost":cost,"order":sequence,"priority":cost+(maxf(0,heuristic.call(next))*0.01 if heuristic.is_valid() else 0.0),"path":path})
	return best if score.is_valid() else []
static func movement(session,unit:Dictionary,path:Array) -> Dictionary:
	var prefix:Array=[];var spent:=0.0
	for i in path.size():
		if i>0:spent+=Move.step_cost(session.field,unit,path[i-1],path[i])
		if spent>unit.move-unit.spent:break
		prefix.append(path[i])
	return {"kind":"move","cell":prefix[-1],"path":prefix} if prefix.size()>1 else {"kind":"end"}
static func choose(session) -> Dictionary:
	var stamp:int=preload("res://combat_profiler.gd").start()
	var result:Dictionary=_profiled_choose(session)
	preload("res://combat_profiler.gd").finish("AI / decision",stamp)
	return result

static func _profiled_choose(session)->Dictionary:
	session.ai_cost_cache.clear()
	var unit:Dictionary=session.selected()
	if session.busy or unit.is_empty() or session.state.phase=="finished":return {"kind":"end"}
	var known:=known_targets(session,unit)
	var visible:Array=known.filter(func(e):return e.visible).map(func(e):return e.target)
	if unit.get("fleeing",false):
		if known.is_empty() or unit.move-unit.spent<1:return {"kind":"end"}
		var p:=position(unit)
		if Move.DIRS.any(func(d):return not Move.inside(session.field,p+d)):return {"kind":"escape"}
		var threat:Vector2i=known[0].p if not known.is_empty() else p
		var options:Array=[]
		for d in Move.DIRS:
			var next:Vector2i=p+d
			if not Move.blocked(session.field,session.state.units,unit,p,next):options.append(next)
		options.sort_custom(func(a,b):
			var da:=Move.distance(a,threat);var db:=Move.distance(b,threat)
			return da>db if da!=db else (a.x<b.x if a.x!=b.x else a.y<b.y))
		return movement(session,unit,[p,options[0]]) if not options.is_empty() else {"kind":"end"}
	var weapon:=weapon_choice(session,unit,visible)
	if weapon!=unit.combat.weapon.item:return {"kind":"weapon","item":weapon}
	var elf:=is_elven_bow(session,unit)
	if elf and threatened(session,unit,position(unit),visible):
		for enemy in visible:
			if unit.combat.get("ranged")==null and session.can_attack(enemy):return {"kind":"attack","target":enemy.id}
		return {"kind":"end"}
	if unit.combat.get("ranged")!=null:
		if unit.ammo<=0 or unit.shots_remaining<=0 or unit.full_move:return {"kind":"end"}
		if elf and unit.spent==0 and not visible.is_empty():
			var route:=search(session,unit,visible,Callable(),unit.move-unit.spent,true,func(p):return archer_score(session,unit,p,visible))
			if route.size()>1:return movement(session,unit,route)
		if not threatened(session,unit,position(unit),visible):
			var target:=ranged_target(session,unit,visible)
			if not target.is_empty():return {"kind":"attack","target":target.id}
		if elf or unit.spent>0:return {"kind":"end"}
		var route:=search(session,unit,visible,func(p):return not threatened(session,unit,p,visible) and visible.any(func(t):return firing(session,unit,p,t)))
		return movement(session,unit,route)
	if known.is_empty() or unit.attacks_remaining<=0:return {"kind":"end"}
	var chosen:Dictionary=known[0];var route:Array=[]
	for entry in known:
		if entry.visible and session.can_attack(entry.target):return {"kind":"attack","target":entry.target.id}
		var candidate:=search(session,unit,visible,func(p):return Move.distance(p,entry.p)==1 and not (Move.key(p)+":"+Move.key(entry.p) in session.field.edges or Move.key(entry.p)+":"+Move.key(p) in session.field.edges),INF,false,Callable(),func(p):return maxi(0,Move.distance(p,entry.p)-1))
		if candidate.size()>1:chosen=entry;route=candidate;break
	if unit.spent>0:return {"kind":"end"}
	if route.is_empty():route=search(session,unit,visible,Callable(),unit.move-unit.spent,false,func(p):return maxi(0,Move.distance(p,chosen.p)-1)*12)
	return movement(session,unit,route)

static func observe(session) -> void:
	# Source movement information events retain the last visible position.
	for unit in session.state.units:
		if unit.alive and not unit.get("fled",false):known_targets(session,unit)

static func step_cost(session,unit:Dictionary,a:Vector2i,b:Vector2i) -> float:
	# Same decision-local directed edge cache as the original navigation adapter.
	var key:=str(unit.id)+":"+Move.key(a)+":"+Move.key(b)
	if session.ai_cost_cache.has(key):return session.ai_cost_cache[key]
	var value:=Move.step_cost(session.field,unit,a,b)
	if session.ai_cost_cache.size()<32768:session.ai_cost_cache[key]=value
	return value
