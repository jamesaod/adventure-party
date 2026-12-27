extends RefCounted
const DIRS := [Vector2i(1,0),Vector2i(1,-1),Vector2i(0,-1),Vector2i(-1,0),Vector2i(-1,1),Vector2i(0,1)]
static func key(p: Vector2i) -> String: return "%d,%d" % [p.x,p.y]
static func distance(a: Vector2i,b: Vector2i) -> int: return maxi(absi(a.x-b.x),maxi(absi(a.y-b.y),absi(a.x+a.y-b.x-b.y)))
static func world(p: Vector2i) -> Vector3: return Vector3((p.x+p.y*0.5)*1.5,0,p.y*sqrt(3.0)*0.75)
static func rounded(x: float,y: float) -> Vector2i:
	var q := int(floor(x+0.5)); var r := int(floor(y+0.5)); var s := int(floor(-x-y+0.5))
	var a := absf(q-x); var b := absf(r-y); var c := absf(s+x+y)
	if a>b and a>c: q=-r-s
	elif b>c: r=-q-s
	return Vector2i(q,r)
static func from_world(p: Vector3) -> Vector2i:
	var r := p.z/(sqrt(3.0)*0.75)
	return rounded(p.x/1.5-r*0.5,r)
static func disk(center: Vector2i,radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i]=[]
	for x in range(-radius,radius+1):
		for y in range(maxi(-radius,-x-radius),mini(radius,-x+radius)+1): cells.append(center+Vector2i(x,y))
	return cells
static func inside(map: Dictionary,p: Vector2i) -> bool: return map.domain.has(key(p)) if map.has("cells") else distance(Vector2i.ZERO,p)<=int(map.radius)
static func wading(depth: float,height: float) -> float:
	var ratio := maxf(0,depth)/height
	if ratio>=1: return INF
	if ratio>=0.8: return 3.0
	if ratio>=0.5: return 2.0
	if ratio>=0.25: return 1.5
	return 1.0
static func step_cost(map: Dictionary,unit: Dictionary,a: Vector2i,b: Vector2i) -> float:
	if map.get("id")=="outdoor-field":
		var highest:=0.0
		for i in 9:
			var p:=world(a).lerp(world(b),float(i)/8.0)
			highest=maxf(highest,preload("res://outdoor_field.gd").walk_depth(p.x,p.z))
		return wading(highest,unit.height)
	var depth := 0.0
	for i in 9:
		var t := float(i)/8
		var p := rounded(lerpf(a.x,b.x,t),lerpf(a.y,b.y,t))
		depth=maxf(depth,float(map.depths.get(key(p),0)))
	return wading(depth,unit.height)
static func blocked(map: Dictionary,units: Array,unit: Dictionary,a: Vector2i,b: Vector2i) -> bool:
	if map.get("id")=="outdoor-field" and preload("res://timber_bridge.gd").crosses_rail(a,b): return true
	if not inside(map,b) or key(b) in map.blocked: return true
	if key(a)+":"+key(b) in map.edges or key(b)+":"+key(a) in map.edges: return true
	for other in units:
		if other.id!=unit.id and other.get("alive",true) and not other.get("fled",false) and int(other.x)==b.x and int(other.y)==b.y: return true
	return false
static func reachable(map: Dictionary,units: Array,unit: Dictionary) -> Dictionary:
	var start := Vector2i(unit.x,unit.y)
	var queue: Array=[{"p":start,"cost":0.0,"path":[start]}]
	var result := {}; var seen := {}; var budget := maxf(0,unit.move-unit.spent)
	var cursor := 0
	while cursor<queue.size() and cursor<24000:
		var best := cursor
		for j in range(cursor+1,queue.size()):
			if queue[j].cost<queue[best].cost: best=j
		var temp=queue[cursor]; queue[cursor]=queue[best]; queue[best]=temp
		var current: Dictionary=queue[cursor]; cursor+=1
		var id := key(current.p)
		if not result.has(id) or result[id].cost>current.cost: result[id]=current
		if current.cost>=budget: continue
		for direction in DIRS:
			var next: Vector2i=current.p+direction
			var cost: float=current.cost+step_cost(map,unit,current.p,next)
			var next_id := key(next)
			if cost>budget or seen.get(next_id,INF)<=cost or blocked(map,units,unit,current.p,next): continue
			seen[next_id]=cost
			var route: Array=current.path.duplicate(); route.append(next)
			queue.append({"p":next,"cost":cost,"path":route})
	return result
static func deploy(map: Dictionary,units: Array) -> bool:
	if map.get("id") in ["old-tollhouse","exploration"]: return load("res://production_map.gd").deploy(map,units)
	var player := Vector2i(-8,0)
	var available: Array[Vector2i]=[]
	if map.has("cells"):
		for cell in map.cells: available.append(Vector2i(int(cell[0]),int(cell[1])))
	else: available=disk(Vector2i.ZERO,17)
	var positions := available.filter(func(p): return inside(map,p) and not key(p) in map.blocked)
	for direction in DIRS:
		var enemy: Vector2i = Vector2i(8,0) if map.get("id")=="outdoor-field" else player+direction*10
		var occupied := {}; var friendly_cells: Array=[]; var valid := true
		for team in ["friendly","hostile"]:
			var anchor: Vector2i=player if team=="friendly" else enemy
			var candidates := positions.duplicate()
			candidates.sort_custom(func(a,b):
				var da := distance(a,anchor); var db := distance(b,anchor)
				return da<db if da!=db else (a.y<b.y if a.y!=b.y else a.x<b.x))
			for unit in units:
				if unit.team!=team: continue
				var found := false
				for p in candidates:
					if occupied.has(key(p)): continue
					if map.get("id")=="outdoor-field":
						if team=="hostile" and world(p).x<6.:continue
						var dry:=true
						for offset in [Vector3.ZERO,Vector3(.45,0,0),Vector3(-.45,0,0),Vector3(0,0,.45),Vector3(0,0,-.45)]:
							var point:Vector3=world(p)+offset
							if preload("res://outdoor_field.gd").sample(point.x,point.z).y>.001:dry=false;break
						if not dry:continue
					if team=="friendly" and distance(p,enemy)<10: continue
					if team=="hostile" and friendly_cells.any(func(f): return distance(p,f)<10): continue
					unit.x=p.x; unit.y=p.y; occupied[key(p)]=true
					if team=="friendly": friendly_cells.append(p)
					found=true; break
				if not found: valid=false; break
			if not valid: break
		if valid: return true
	return false

static func plan(map: Dictionary,units: Array,id: String,destination: Vector2i) -> Dictionary:
	var index := units.find_custom(func(u): return u.id==id)
	if index<0: return {}
	var unit: Dictionary=units[index]
	var cells := reachable(map,units,unit)
	if not cells.has(key(destination)): return {}
	var route: Dictionary=cells[key(destination)]
	if route.path.size()<2: return {}
	return route
