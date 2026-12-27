extends RefCounted
## Immutable closed-door geometry compiled by production browser rules.
const Move=preload("res://movement_rules.gd")
static func cells(field: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	for p in field.cells: result.append(Vector2i(int(p[0]),int(p[1])))
	return result
static func source_point(p: Vector2i) -> Array: return [64.0*(p.x+p.y*0.5),31.5*p.y]
static func cross(a: Array,b: Array,p: Array) -> float: return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])
static func on_segment(a: Array,b: Array,p: Array) -> bool:
	return absf(cross(a,b,p))<=0.0001 and p[0]>=minf(a[0],b[0])-0.0001 and p[0]<=maxf(a[0],b[0])+0.0001 and p[1]>=minf(a[1],b[1])-0.0001 and p[1]<=maxf(a[1],b[1])+0.0001
static func intersects(a: Array,b: Array,c: Array,d: Array) -> bool:
	var c1:=cross(a,b,c); var c2:=cross(a,b,d); var c3:=cross(c,d,a); var c4:=cross(c,d,b)
	return (((c1>0.0001 and c2< -0.0001) or (c1< -0.0001 and c2>0.0001)) and ((c3>0.0001 and c4< -0.0001) or (c3< -0.0001 and c4>0.0001))) or on_segment(a,b,c) or on_segment(a,b,d) or on_segment(c,d,a) or on_segment(c,d,b)
static func visible(field: Dictionary,a: Vector2i,b: Vector2i) -> bool:
	if a==b: return true
	if field.has("sight"):return clear_line(field.sight,a,b)
	var polygon: Array=field.visibility_polygons.get(Move.key(a),[])
	var p:=source_point(b); var inside:=false
	for i in polygon.size():
		var first: Array=polygon[(i+polygon.size()-1)%polygon.size()]; var second: Array=polygon[i]
		if on_segment(first,second,p): return true
		if (first[1]>p[1])!=(second[1]>p[1]) and p[0]<(second[0]-first[0])*(p[1]-first[1])/(second[1]-first[1])+first[0]: inside=not inside
	return inside
static func clear_line(segments:Array,a:Vector2i,b:Vector2i)->bool:
	var first:=source_point(a);var second:=source_point(b)
	for segment in segments:
		if intersects(first,second,segment[0],segment[1]):return false
	return true
static func projectile_clear(field: Dictionary,a: Vector2i,b: Vector2i) -> bool:
	var first:=source_point(a); var second:=source_point(b)
	if field.has("shots"):return clear_line(field.shots,a,b)
	for wall in field.walls:
		if wall.blocksLOS and intersects(first,second,[wall.a.x,wall.a.y],[wall.b.x,wall.b.y]): return false
	return true
static func deploy(field: Dictionary,units: Array) -> bool:
	var legal:=cells(field).filter(func(p): return not Move.key(p) in field.blocked)
	var reached: Dictionary={}; var queue: Array=[Vector2i.ZERO]; var cursor:=0
	while cursor<queue.size():
		var current: Vector2i=queue[cursor]; cursor+=1
		if reached.has(Move.key(current)): continue
		reached[Move.key(current)]=true
		for direction in Move.DIRS:
			var next: Vector2i=current+direction
			if not reached.has(Move.key(next)) and not Move.blocked(field,[],{"id":"deployment"},current,next): queue.append(next)
	var occupied: Dictionary={}
	for team in ["friendly","hostile"]:
		var anchor: Array=[0.0,0.0] if team=="friendly" else [256.0,-4.0*63.0/(sqrt(3.0)/2.0)]
		if team=="hostile" and field.has("enemy"):anchor=field.enemy
		var candidates:=legal.filter(func(p): return reached.has(Move.key(p)))
		if field.has("enemy"):
			var clear:=candidates.filter(func(p):return visible(field,Vector2i.ZERO,p) and not occupied.has(Move.key(p)))
			if team=="hostile":
				var distant:=clear.filter(func(p):return Move.distance(Vector2i.ZERO,p)>=3)
				if distant.size()>=2:clear=distant
				if not field.inside:
					var exterior:=clear.filter(func(p):
						var pos:=Move.world(p)
						var tile:=Vector2(field.origin[0]+pos.x/field.spacing+0.5,field.origin[1]+pos.z/field.spacing+0.5)
						for h in field.homes:
							if Rect2(h.x,h.z,h.width,h.depth).grow(0.45).has_point(tile):return false
						return true)
					if exterior.size()>=2:
						clear=exterior
						if not clear.any(func(p):return Vector2(source_point(p)[0],source_point(p)[1]).distance_to(Vector2(anchor[0],anchor[1]))<80):
							anchor=[-anchor[1]*64/31.5,anchor[0]*31.5/64]
			else:
				var level:=clear.filter(func(p):return p.y==0 and abs(p.x)<=1)
				if level.size()>=2:clear=level
			if clear.size()>=2:candidates=clear
		candidates.sort_custom(func(a,b):
			var ap:=source_point(a); var bp:=source_point(b)
			var da: float=pow(ap[0]-anchor[0],2)+pow(ap[1]-anchor[1],2); var db: float=pow(bp[0]-anchor[0],2)+pow(bp[1]-anchor[1],2)
			return da<db if da!=db else (a.y<b.y if a.y!=b.y else a.x<b.x))
		for unit in units:
			if unit.team!=team: continue
			var found:=false
			for p in candidates:
				if occupied.has(Move.key(p)): continue
				unit.x=p.x; unit.y=p.y; occupied[Move.key(p)]=true; found=true; break
			if not found: return false
	return true
