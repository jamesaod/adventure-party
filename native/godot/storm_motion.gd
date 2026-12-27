extends RefCounted
## One instance per resident. No state here belongs to a recycled skeleton.
# Temperament, relaxed stride, arm swing, curiosity, expressiveness, pace
const TYPES=[
	["Reserved",.94,.7,.35,.68,.96],
	["Outgoing",1.025,1.16,.84,1.15,1.02],
	["Curious",.95,.93,1.22,.98,.97],
	["Purposeful",1.065,1.08,.28,.88,1.07],
	["Easygoing",1.,.86,.68,.84,.92],
	["Spirited",1.025,1.24,.93,1.12,1.06]
]
var temperament
var style
var expression
var curiosity
var stride_bias
var swing_bias
var pace
var youth
var senior
var habit
var broad
var alert
var patrol
var loaded
var urgent
var stride
var indoor_stride
var speed
var lean
var swing
var elbow
var lift
var sway
var glance
var phase_offset
var arm_bias
var blend=0.
var stride_now=0.
var inside=false
var stairs=false
var turn=0.

func _init(p):
	# Use a private seed so adding a trait cannot change costumes or schedules.
	var rng=RandomNumberGenerator.new()
	rng.seed=747123+int(p.home)*101+p.id*7919
	var trait_row=TYPES[rng.randi_range(0,TYPES.size()-1)]
	temperament=trait_row[0]
	youth=1.-smoothstep(15.,24.,p.age)
	senior=smoothstep(46.,64.,p.age)
	habit=rng.randf_range(-1.,1.)
	phase_offset=rng.randf_range(0.,TAU)
	arm_bias=rng.randf_range(-.13,.13)
	broad=p.trade in ["Stevedore","Smith","Mason","Carpenter","Cooper","Tanner"]
	alert=p.trade.begins_with("Watch")
	pace=trait_row[5]*rng.randf_range(.97,1.03)*(1.+.045*youth-.136*senior)
	curiosity=trait_row[3]*rng.randf_range(.86,1.11)
	expression=trait_row[4]*rng.randf_range(.93,1.05)
	stride_bias=trait_row[1]*(1.+habit*.048-.105*senior-.07*youth)
	swing_bias=trait_row[2]*rng.randf_range(.93,1.075)*(1.+youth*.14-senior*.28)
	indoor_stride=p.height*clampf(1.23*stride_bias,1.02,1.4)

func route(p,length):
	var act=p.act
	patrol=alert and act=="Patrolling"
	loaded=p.day[p.idx-1][2]=="Buying"
	urgent=act=="Delivering" or (p.trade=="Courier" and act=="Sorting")
	var multiplier=pace
	if urgent:multiplier*=1.25
	elif patrol:multiplier=lerpf(multiplier,1.04,.68)
	elif act=="Visiting":multiplier*=.94
	elif act=="Working":multiplier*=1.045
	# Aisle reservations, timed arrivals and furniture paths use the original speed.
	speed=p.speed
	if length>0. and p.routine==null and act in ["Patrolling","Working","Visiting","Delivering","Sorting","Returning","Off duty"]:
		var available=(p.until-p.begin)*6.
		var minimum=length/maxf(.1,available-.8)
		speed=clampf(p.speed*multiplier,minf(p.speed,minimum),1.89)
	var profile=stride_bias
	lean=.045+.022*habit+.106*senior-.012*youth
	swing=.355*swing_bias
	lift=.102+.027*youth-.022*senior
	elbow=.23+.055*habit
	sway=.034+.013*habit
	glance=curiosity
	style="Relaxed stride"
	if senior>.38:style="Measured steps"
	elif youth>.35:style="Light steps"
	elif temperament=="Purposeful":style="Long stride"
	elif temperament=="Reserved":style="Compact stride"
	if broad:
		lean+=.039
		sway+=.028
		elbow+=.065
		swing*=.84
		style="Heavy stride"
	if p.apprentice:
		sway+=.015
		elbow+=.115
		lift+=.021
		style="Springy steps"
	if urgent:
		lean+=.132
		elbow+=.57
		swing*=1.32
		lift+=.043
		glance*=.24
		style="Courier's hurry"
	elif patrol:
		profile=lerpf(profile,1.085,.65)
		lean*=.24
		elbow=.125
		swing=.44+.05*habit
		lift=.143
		sway*=.5
		glance=1.12
		style="Watch patrol"
	elif loaded:
		profile*=.917
		lean+=.045
		sway+=.02
		style="Basket carry"
	elif act=="Visiting" or act=="Buying":
		profile*=.96
		glance*=1.36
		style="Strolling"
	elif act=="Trading" or act=="Working":
		lean+=.038
		glance*=.64
	stride=p.height*clampf((1.36+.26*(speed-1.28))*profile,1.04,1.58)

func describe(p):
	if p.travel:return style
	if stairs:return "On the stairs"
	if p.stroll:return "Short indoor steps"
	return ""

func scan(clock):
	var cycle=clock*(.73+habit*.12)+phase_offset
	# Look to either side briefly, with a pause facing forward between glances.
	var v=sin(cycle)
	return clampf(turn*.54+glance*.46*v*smoothstep(.53,.97,absf(v)),-.7,.7)

func reset_step():
	blend=0.
	stairs=false
	turn=0.
	inside=false

func phase(distance,length,indoor,returning=false):
	inside=indoor
	stride_now=indoor_stride if indoor else stride
	blend=smoothstep(0.,.32,minf(distance,length-distance))
	return (length-distance if returning else distance)*TAU/stride_now

# A clear view along a real street. Sweep the player capsule to avoid placing
# the observer behind a wall, in a doorway, or on the far side of a stall.
static func viewpoint(sim,p,side_view):
	var start=Transform3D(Basis.IDENTITY,Vector3(p.target.x,.91,p.target.y))
	var offsets=[Vector2(.72,2.65),Vector2(1.65,2.12),Vector2(2.55,.65)] if side_view else [Vector2(4.7,1.66),Vector2(4.25,1.1),Vector2(3.8,.77)]
	for offset in offsets:
		for side in [-1.,1.]:
			var point=p.target+p.dir*offset.x+p.dir.orthogonal()*offset.y*side
			if sim.level(point)<0.:continue
			var eye=Vector3(point.x,.91,point.y)
			if not sim.town.player.test_move(start,eye-start.origin):return eye
	return null

static func show(sim,p,eye,side_view):
	var facing=sim.town.v2(eye)-p.target
	if not side_view:facing-=p.dir*1.75
	sim.town.start_view(0)
	sim.town.player.position=eye
	sim.town.yaw=atan2(facing.x,facing.y)
	sim.town.pitch=-.25 if side_view else -.19
	sim.night.reset_sound()
	sim.refresh()
	sim.inspector.inspect_id(p.id)

static func browse(sim):
	var total=sim.people.size()
	var candidates=[]
	for i in range(1,total+1):
		var p=sim.people[(sim.last_walker+i)%total]
		if not p.travel or p.in_house or p.door>=0 or p.greeting!=null:continue
		var lengths=sim.distances[p.track]
		var distance=((sim.time-p.begin)*6.-sim.street.lost(p.greetings.get(p.idx),sim.time*6.))*p.motion.speed
		var j=lengths.bsearch(distance)
		if j>=lengths.size() or lengths[j]-distance<5.:continue
		var priority=i
		if sim.seen_styles.has(p.motion.style):priority+=total
		candidates.append([priority,p.id])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	for candidate in candidates:
		var p=sim.people[candidate[1]]
		sim.locate(p)
		var eye=viewpoint(sim,p,false)
		if eye==null:continue
		if candidate[0]>total:sim.seen_styles.clear()
		sim.seen_styles[p.motion.style]=true
		sim.last_walker=p.id
		show(sim,p,eye,false)
		return true
	return false

static func verify(sim):
	await sim.get_tree().physics_frame
	await sim.get_tree().physics_frame
	var saved=sim.time
	var rate=sim.rate
	sim.rate=3
	var profiles={}
	var variations={}
	var cases={}
	var trips=0
	var fixed=0
	var overnight=0
	for p in sim.people:
		var m=p.motion
		profiles[m.temperament]=true
		for i in p.day.size():
			sim.time=p.day[i][0]+.00001
			p.idx=-1
			sim.locate(p)
			var distance=sim.distances[p.track][-1]
			if distance<.01:continue
			trips+=1
			var greeting=p.greetings.get(i)
			var duration=distance/m.speed+(greeting.delay if greeting!=null else 0.)
			assert(duration<(p.until-p.begin)*6.+.005)
			if p.begin+duration/6.>1440.:
				sim.time=1439.9999
				sim.locate(p)
				var before=p.target
				var pace_before=m.speed
				sim.time=.0001
				sim.locate(p)
				assert(p.travel and absf(m.speed-pace_before)<.0001 and p.target.distance_to(before)<.004)
				overnight+=1
			if p.routine!=null or p.act in ["Buying","Chatting"]:
				assert(m.speed==p.speed)
				fixed+=1
			assert(m.stride>0. and m.stride<=p.height*1.581)
			var kind=""
			if m.urgent:kind="courier"
			elif m.patrol:kind="watch"
			elif m.loaded:kind="basket"
			elif p.apprentice:kind="apprentice"
			elif p.age>=59:kind="older"
			elif m.broad:kind="worker"
			var period=m.stride/m.speed
			if not variations.has(kind):variations[kind]=[0,0.,0.]
			var stats=variations[kind]
			stats[0]+=1
			stats[1]+=period
			stats[2]+=m.speed
			if kind=="" or cases.has(kind) or distance<9.:continue
			for j in range(1,sim.routes[p.track].size()):
				var lengths=sim.distances[p.track]
				if lengths[j]-lengths[j-1]<6.:continue
				var when=p.begin+(lengths[j]+lengths[j-1])*.5/(6.*m.speed)
				sim.time=when
				sim.locate(p)
				if p.in_house or not p.travel or when<400. or when>1100.:continue
				var eye=viewpoint(sim,p,true)
				if eye==null:continue
				cases[kind]=[p.id,when,m.stride,m.speed,eye]
				break
	assert(profiles.size()==TYPES.size() and cases.size()==6)
	print("Motion profiles ",profiles.size()," journeys ",trips," fixed arrivals ",fixed," overnight ",overnight)
	for kind in cases:
		var stats=variations[kind]
		print("Gait ",kind," mean cycle ",snappedf(stats[1]/stats[0],.01)," speed ",snappedf(stats[2]/stats[0],.01))
		var sample=cases[kind]
		var p=sim.people[sample[0]]
		sim.town.start_view(0)
		sim.seek(sample[1])
		show(sim,p,sample[4],true)
		assert(sim.actors.has(p.id))
		await sim.town.shot("walk-"+kind)
		var body=sim.actors[p.id]
		assert(p.motion.stride==sample[2] and p.motion.speed==sample[3])
		assert(sim.inspector.personality.text.contains(p.motion.temperament))
		for bone in body.get_bone_count():assert(body.get_bone_global_pose(bone).is_finite())
		# Check the ankle's forward position through four phases of left stance.
		var contact=0.
		for t in [.03,.15,.28,.42]:
			var angle=p.motion.phase((t+1.)*p.motion.stride,8.,false)
			sim.cast.pose(body,angle,1.,t,p.act,"",0.,0.,null,p.motion)
			var foot=body.get_bone_global_pose(sim.cast.indices.Ankle_L).origin
			var z=foot.z*p.height+t*p.motion.stride
			if t==.03:contact=z
			assert(absf(z-contact)<.007 and absf(foot.y-.056)<.008)
		sim.inspector.close()
	sim.seek(600.)
	var styles={}
	for i in 4:
		var ok=browse(sim)
		assert(ok and sim.inspector.selected==sim.last_walker)
		var selected=sim.people[sim.last_walker]
		styles[selected.motion.style]=true
		await sim.town.shot("walker-view-"+str(i))
		assert(sim.town.room_id==-1 and sim.time==600.)
	assert(styles.size()>=3)
	print("Walker views ",styles.keys())
	sim.seen_styles.clear()
	sim.last_walker=-1
	sim.inspector.close()
	sim.town.start_view(0)
	sim.rate=rate
	sim.seek(saved)
	print("Walking checks passed")
