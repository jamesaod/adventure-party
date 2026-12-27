extends RefCounted
## Local movement belongs to this frame's cast, not to the schedule. Use the
## last rendered positions so interpolation cannot undo a passing manoeuvre.
const GAP=.70
const CELL=4.
const HORIZON=1.02
var query=PhysicsShapeQueryParameters3D.new()
var space
var rows=[]
var positions={}

func _init():
	var capsule=CapsuleShape3D.new()
	capsule.radius=.25
	capsule.height=1.50
	query.shape=capsule
	query.margin=.008

class Walker:
	var id:int
	var base:Vector2
	var prev:Vector2
	var pos:Vector2
	var velocity:Vector2
	var avoid=Vector2.ZERO
	var height:float
	var weight:float
	var reset:bool
	var fixed:bool
	var close=[]

# The sweep starts on the checked route. A wall, stall or door can shorten a
# sidestep. The unblocked partner will then take the remaining displacement.
func constrain_offset(w,point:Vector2)->Vector2:
	var offset=point-w.base
	if offset.length_squared()<.000001:return point
	query.transform=Transform3D(Basis.IDENTITY,Vector3(w.base.x,w.height+.82,w.base.y))
	query.motion=Vector3(offset.x,0.,offset.y)
	var fraction=space.cast_motion(query)[0]
	return w.base+offset*fraction

func anticipate(a,b,delta:Vector2):
	var relative=a.velocity-b.velocity
	var speed2=relative.length_squared()
	if speed2<.04:return
	var t=-delta.dot(relative)/speed2
	if t<=-.16 or t>HORIZON:return
	var across=relative.orthogonal().normalized()
	var side=across.dot(delta)
	if absf(side)>.91:return
	# Opposite paths get opposite offsets even when their centres coincide.
	if side<-.005:across=-across
	var strength=(.91-absf(side))*(1.-smoothstep(.32,HORIZON,t))
	var shift=across*strength/(a.weight+b.weight)
	a.avoid+=shift*a.weight
	b.avoid-=shift*b.weight

func project(a,b):
	var delta=a.pos-b.pos
	var gap=GAP
	var d2=delta.length_squared()
	var old=a.prev-b.prev
	# At high closing speeds retain the old ordering until the walkers
	# have moved far enough to pass on different sides.
	var swept=not a.reset and not b.reset and old.dot(delta)<0. and old.length_squared()>.04
	if not swept and d2>=(gap-.0005)*(gap-.0005):return false
	var axis=old.normalized() if swept else delta.normalized()
	if axis==Vector2.ZERO:
		axis=(a.velocity-b.velocity).orthogonal().normalized()
		if axis==Vector2.ZERO:axis=Vector2.RIGHT if a.id>b.id else Vector2.LEFT
	var distance=gap-delta.dot(axis)
	var before=a.pos
	if a.weight>0.:a.pos=constrain_offset(a,a.pos+axis*distance*(a.weight/(a.weight+b.weight)))
	if b.weight>0.:b.pos=constrain_offset(b,b.pos-axis*(distance-(a.pos-before).dot(axis)))
	var left=gap-(a.pos-b.pos).dot(axis)
	if left>.001 and a.weight>0.:a.pos=constrain_offset(a,a.pos+axis*left)
	return true

func gather(sim):
	# The visible set changes on the population tick. Reuse walkers between
	# ticks and keep the same pair ordering across changes of viewpoint.
	rows.clear()
	for p in sim.active:
		var w=Walker.new()
		w.id=p.id
		rows.append(w)
	rows.sort_custom(func(a,b):return a.id<b.id)

func solve(sim,dt):
	space=sim.get_world_3d().direct_space_state
	var buckets={}
	var viewer=sim.town.player.position
	var blend=1.-exp(-dt*14.)
	for w in rows:
		var p=sim.people[w.id]
		var body=sim.actors[w.id]
		w.close.clear()
		w.avoid=Vector2.ZERO
		w.base=p.target
		w.height=p.floor_y
		w.fixed=(p.task!="" and not p.stroll) or p.motion.stairs or p.rest>0. or p.change>=0.
		if p.door>=0:
			var center=sim.town.v2(sim.town.entrances[p.door].origin)
			if not sim.town.leaves[p.door].has_meta("opened") and w.base.distance_to(center)<.57:
				w.base=center-p.dir*.57
		w.reset=body.get_meta("reset")
		w.prev=w.base if w.reset else sim.town.v2(body.position)
		w.pos=w.base if w.reset else w.prev.lerp(w.base,blend)
		var walking=p.travel or p.stroll
		w.velocity=p.dir*p.motion.speed*p.street_step if walking else Vector2.ZERO
		w.weight=0. if w.fixed else (1. if walking and p.street_step>.1 else .06)
		if not sim.town.overhead and not w.fixed and p.door<0 and absf(viewer.y-.81-w.height)<1.45:
			var delta=w.base-sim.town.v2(viewer)
			if delta.length_squared()<.94:w.avoid+=delta.normalized()*minf(.97-delta.length(),.32 if walking else .15)
		var cell=Vector2i((w.base/CELL).floor())
		for x in range(-1,2):
			for z in range(-1,2):
				var key=cell+Vector2i(x,z)
				if not buckets.has(key):continue
				for other in buckets[key]:
					if absf(other.height-w.height)>1.45 or (w.fixed and other.fixed):continue
					var delta=w.base-other.base
					if delta.length_squared()>CELL*CELL:continue
					if delta.length_squared()<4. or w.prev.distance_squared_to(other.prev)<4.:w.close.append(other)
					if walking or other.velocity!=Vector2.ZERO:anticipate(w,other,delta)
		if not buckets.has(cell):buckets[cell]=[]
		buckets[cell].append(w)
	# Resolve every pair in a bucket, including several people in one cell.
	# Use stable ID order, independent of which way the camera is looking.
	for w in rows:
		if not w.fixed:
			sim.freight.make_way(self,w,sim.people[w.id],blend)
			var adjustment=w.avoid.limit_length(.84 if w.weight>.1 else .12)
			if adjustment!=Vector2.ZERO:adjustment=constrain_offset(w,w.base+adjustment)-w.base
			w.pos+=adjustment*(1. if w.reset else blend)
	for iteration in 6:
		var moved=false
		for w in rows:
			for other in w.close:
				if project(w,other):moved=true
		for w in rows:
			sim.trade.avoid(self,w,sim.people[w.id])
			sim.freight.protect(self,w,sim.people[w.id])
		if not moved:break
	positions.clear()
	for w in rows:positions[w.id]=w.pos
	return positions

func verify(sim):
	var saved=sim.time
	var rate=sim.rate
	sim.rate=3
	sim.town.start_view(0)
	sim.seek(600.)
	await sim.get_tree().physics_frame
	var count=0
	var conflicts=0
	var overlaps_before=0
	var worst=10.
	var bad=[]
	var prior={}
	var started=Time.get_ticks_msec()
	for site in [[0,480.],[0,600.],[0,1050.],[1,480.],[1,600.],[1,1050.]]:
		sim.town.start_view(site[0])
		var at=site[1]
		sim.seek(at)
		prior.clear()
		for tick in 181:
			sim.time=at+tick/120.
			for p in sim.active:sim.locate(p)
			var solved=solve(sim,.05)
			var grid={}
			for p in sim.active:
				var body=sim.actors[p.id]
				var pt=solved[p.id]
				body.position=Vector3(pt.x,p.floor_y,pt.y)
				body.set_meta("reset",false)
				if p.in_house or p.door>=0:continue
				var key=Vector2i((p.target/2.).floor())
				for x in range(-1,2):
					for z in range(-1,2):
						for b in grid.get(key+Vector2i(x,z),[]):
							if not (p.travel or b.travel):continue
							if p.target.distance_squared_to(b.target)<.55*.55:overlaps_before+=1
							var delta=pt-solved[b.id]
							if delta.length_squared()>1.:continue
							count+=1
							var old=prior.get(p.id,pt)-prior.get(b.id,solved[b.id])
							var distance=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,old,delta).length()
							worst=minf(worst,distance)
							if distance<.55:
								conflicts+=1
								if bad.size()<3:bad.append([p.id,b.id,sim.time,distance])
				if not grid.has(key):grid[key]=[]
				grid[key].append(p)
			prior=solved.duplicate()
	print("Crowd checks ",count," close passes sampled, minimum ",worst," raw overlaps ",overlaps_before," remaining ",conflicts," ",bad," time ",Time.get_ticks_msec()-started," ms")
	assert(count>0 and overlaps_before>0 and conflicts==0)
	check_lane(sim)
	sim.town.start_view(0)
	sim.seek(saved)
	sim.rate=rate

# Exercise two strangers following exactly the same centreline in opposite
# directions, beside a real obstruction. No planned greeting offsets here.
func check_lane(sim):
	sim.town.start_view(0)
	for e in sim.street.events:
		var centre=(e.a+e.b)*.5
		var axis=e.va.normalized()
		if not sim.street.clear(sim,centre-axis*2.,centre+axis*2.):continue
		var normal=axis.orthogonal()
		if sim.street.clear(sim,centre,centre+normal*1.4) and sim.street.clear(sim,centre,centre-normal*1.4):continue
		if not sim.street.clear(sim,centre-normal*.54,centre+normal*.54):continue
		sim.town.player.position=Vector3(centre.x+axis.x*4.,.91,centre.y+axis.y*4.)
		sim.seek((e.start+.3)/6.)
		var a=sim.people[e.first]
		var b=sim.people[e.second]
		rows=rows.filter(func(w):return w.id in [a.id,b.id])
		assert(rows.size()==2)
		var closest=INF
		var final_gap=0.
		var prev=axis*-4.
		for tick in 121:
			var distance=tick/30.-2.
			a.dir=axis
			b.dir=-axis
			a.target=centre+axis*distance
			b.target=centre-axis*distance
			a.street_step=1.
			b.street_step=1.
			var result=solve(sim,.025)
			var delta=result[a.id]-result[b.id]
			var gap=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,prev,delta).length()
			closest=minf(closest,gap)
			prev=delta
			final_gap=delta.dot(axis)
			for p in [a,b]:
				var body=sim.actors[p.id]
				body.position=Vector3(result[p.id].x,.104,result[p.id].y)
				body.set_meta("reset",false)
		print("Crowd lane minimum ",closest," final gap ",final_gap)
		assert(closest>.6 and final_gap>3.)
		return
	assert(false,"No test lane found")


