extends RefCounted
## Paired street encounters on the repeating town clock, independent of the actor pool.
const Social=preload("res://storm_social.gd")
const BRAKE=.54
const LEAD=.72
const PASS=1.38
const RANGE=2.42
var events=[]
var preview=false
var next_kind=0
var last_preview=-1

func prepare(sim):
	var then=Time.get_ticks_msec()
	var saved=sim.time
	var journeys=[]
	var circles=[]
	var blocks={}
	var shops={}
	var trades={}
	for p in sim.people:
		circles.append({})
		journeys.append([])
		var door=sim.town.v2(sim.town.entrances[int(p.home)].origin)
		var cell=Vector2i((door/18.).floor())
		for x in range(-1,2):
			for y in range(-1,2):
				for id in blocks.get(cell+Vector2i(x,y),[]):
					var other=sim.people[id]
					var d=sim.town.v2(sim.town.entrances[int(other.home)].origin).distance_to(door)
					if d<18.:circles[id][p.id]="Neighbour"
		if not blocks.has(cell):blocks[cell]=[]
		blocks[cell].append(p.id)
		# Residents in the same occupation know a small local circle of peers.
		var trade="Watch" if p.motion.alert else p.trade
		if not trades.has(trade):trades[trade]=[]
		for id in trades[trade]:
			if trade=="Watch" or (id*19+p.id*31)%7==0:
				if not circles[id].has(p.id):circles[id][p.id]="Trade acquaintance"
		trades[trade].append(p.id)
		var place=sim.room.get(int(p.get("work",-1)),-1)
		if place>=0:
			if not shops.has(place):shops[place]=[]
			for id in shops[place]:circles[id][p.id]="Coworker"
			shops[place].append(p.id)
		for i in p.day.size():
			sim.time=p.day[i][0]+.00001
			sim.locate(p)
			var duration=sim.distances[p.track][-1]/p.motion.speed
			if duration<2.5:continue
			var start=p.begin*6.
			var slack=(p.until-p.begin)*6.-duration
			var flexible=p.routine==null and not (p.motion.urgent or p.motion.patrol or p.motion.loaded) and p.act in ["Working","Visiting","Returning","Off duty"]
			journeys[p.id].append({"id":p.id,"slot":i,"track":p.track,"speed":p.motion.speed,
				"start":start,"end":minf(8640.,start+duration),"free":slack if flexible else 0.})
		p.idx=-1
	sim.time=saved
	for s in sim.social.sessions:
		if not s.meal:circles[mini(s.first,s.second)][maxi(s.first,s.second)]="Market friend"
	var choices=[]
	for p in sim.people:
		for id in p.kin:
			if id>p.id:circles[p.id][id]="Family"
		for id in circles[p.id]:
			var other=journeys[id]
			var j=0
			for a in journeys[p.id]:
				while j<other.size() and other[j].end<a.start:j+=1
				for k in range(j,other.size()):
					var b=other[k]
					if b.start>a.end:break
					if minf(a.end,b.end)-maxf(a.start,b.start)<PASS:continue
					crossing(sim,a,b,circles[p.id][id],choices)
	# Reserve both sides together. A stop only spends slack at the destination,
	# so it cannot move the next appointment or invalidate another meeting.
	choices.sort_custom(func(a,b):return a.start<b.start)
	var last={}
	var pairs={}
	var counts={"Nod":0,"Wave":0,"Chat":0}
	for e in choices:
		var a=sim.people[e.first]
		var b=sim.people[e.second]
		if a.greetings.has(e.slot_a) or b.greetings.has(e.slot_b):continue
		if e.start<maxf(last.get(a.id,0.),last.get(b.id,0.)):continue
		var pair=Vector2i(a.id,b.id)
		if e.start<pairs.get(pair,0.):continue
		if not clear(sim,e.a,e.b) or not clear(sim,e.a-e.va*LEAD,e.b-e.vb*LEAD):continue
		if not plan_passing(sim,e):continue
		a.greetings[e.slot_a]=e
		b.greetings[e.slot_b]=e
		last[a.id]=e.end+18.
		last[b.id]=e.end+18.
		pairs[pair]=e.end+480.
		counts[e.kind]+=1
		events.append(e)
	sim.night.speech.plan(sim,events)
	print("Street encounters ",counts," planned in ",Time.get_ticks_msec()-then," ms")

static func clear(sim,a,b):
	var from=Transform3D(Basis.IDENTITY,Vector3(a.x,1.,a.y))
	return not sim.town.player.test_move(from,Vector3(b.x-a.x,0.,b.y-a.y))

# Advance the two polylines in time order. Solve the first inward crossing
# of the recognition radius on a straight stretch with both people facing in.
func crossing(sim,a,b,tie,choices):
	var da=sim.distances[a.track]
	var db=sim.distances[b.track]
	var ra=sim.routes[a.track]
	var rb=sim.routes[b.track]
	var start=maxf(a.start,b.start)
	var i=maxi(1,da.bsearch((start-a.start)*a.speed))
	var j=maxi(1,db.bsearch((start-b.start)*b.speed))
	var end=minf(a.end,b.end)
	while i<da.size() and j<db.size() and start+PASS<=end:
		# Skip spans that cannot bring the two within range even at full
		# closing speed. Keep the lead-in for the first possible greeting.
		var pa=sim.points[ra[i-1]].lerp(sim.points[ra[i]],inverse_lerp(da[i-1],da[i],(start-a.start)*a.speed))
		var pb=sim.points[rb[j-1]].lerp(sim.points[rb[j]],inverse_lerp(db[j-1],db[j],(start-b.start)*b.speed))
		var earliest=start+(pa.distance_to(pb)-RANGE)/(a.speed+b.speed)
		if earliest>end:return
		if earliest>start+LEAD+2.:
			start=earliest-LEAD-.01
			i=da.bsearch((start-a.start)*a.speed)
			j=db.bsearch((start-b.start)*b.speed)
			continue
		var ta=a.start+da[i]/a.speed
		var tb=b.start+db[j]/b.speed
		var finish=minf(ta,tb)
		if finish-start>=PASS and not (sim.inside_nodes.has(ra[i-1]) or sim.inside_nodes.has(ra[i]) or sim.inside_nodes.has(rb[j-1]) or sim.inside_nodes.has(rb[j])):
			var u=sim.points[ra[i-1]].direction_to(sim.points[ra[i]])
			var v=sim.points[rb[j-1]].direction_to(sim.points[rb[j]])
			if u.dot(v)<.25:
				var x=pa
				var y=pb
				var dv=u*a.speed-v*b.speed
				var delta=y-x
				var along=delta.dot(dv)
				var disc=along*along-dv.length_squared()*(delta.length_squared()-RANGE*RANGE)
				if disc>0.:
					var t=(along-sqrt(disc))/dv.length_squared()
					if t>=LEAD and t+PASS-LEAD<=finish-start and start+t+PASS<8640.:
						x+=u*a.speed*t
						y+=v*b.speed*t
						var aim=x.direction_to(y)
						if u.dot(aim)>.26 and v.dot(-aim)>.26 and sim.level(x)>=0. and sim.level(y)>=0.:
							if propose(sim,a,b,x,y,u,v,start+t,finish,tie,choices):return
		if ta<=tb:i+=1
		if tb<=ta:j+=1
		start=finish

static func response(p,close):
	if p.motion.temperament=="Reserved":return "Nod"
	if p.motion.temperament=="Purposeful" and not close:return "Nod"
	if close or p.motion.temperament in ["Outgoing","Spirited"]:return "Wave"
	return "Nod"

func propose(sim,a,b,x,y,u,v,at,finish,tie,choices):
	var first=sim.people[a.id]
	var second=sim.people[b.id]
	var close=tie in ["Family","Market friend","Coworker"]
	var seed_id=(a.id*197+b.id*71+a.slot*43+b.slot*17)%101
	var affable=first.motion.expression+second.motion.expression
	var length=6.6+float(seed_id%25)*.1
	var chat=minf(a.free,b.free)>length+2. and at+length+1.<8640. and seed_id<(68. if close else 29.)+(affable-1.9)*55.
	var left=response(first,close)
	var right=response(second,close)
	var kind="Wave" if left=="Wave" or right=="Wave" else "Nod"
	var end=at+PASS-LEAD
	if chat:
		var hold_a=x+u*a.speed*BRAKE*.5
		var hold_b=y+v*b.speed*BRAKE*.5
		if hold_a.distance_to(hold_b)<2.12 and absf(sim.level(hold_a)-sim.level(hold_b))<.01:
			kind="Chat"
			end=at+length+BRAKE
	# Leave a buffer around both doorways even on segments with an entrance endpoint.
	for trip in [a,b]:
		var track=sim.routes[trip.track]
		var k=sim.distances[trip.track].bsearch((at-trip.start)*trip.speed)
		for node in [track[k-1],track[k]]:
			var point=sim.points[node]
			if sim.doors.has(point.snapped(Vector2.ONE*.001)) and minf(point.distance_to(x),point.distance_to(y))<3.1:return false
	choices.append({"first":a.id,"second":b.id,"slot_a":a.slot,"slot_b":b.slot,
		"start":at-LEAD,"end":end,"delay":length if kind=="Chat" else 0.,
		"a":x,"b":y,"straight":finish-at,"va":u*a.speed,"vb":v*b.speed,"tie":tie,"kind":kind,
		"left":left,"right":right,"offset":seed_id,"meal":false})
	return true

# For head-on meetings choose two clear passing lanes. The shared offset is
# perpendicular to relative velocity and returns to zero before either turn.
static func plan_passing(sim,e):
	var dv=e.va-e.vb
	var between=e.b-e.a
	e.cross=between.dot(dv)/dv.length_squared()
	var across=between-dv*e.cross
	e.shift=Vector2.ZERO
	if across.length()>=.8:return true
	if e.straight<e.cross+.48:return false
	var axis=dv.orthogonal().normalized()
	if axis.dot(across)<0.:axis=-axis
	for side in [1.,-1.]:
		var shift=(axis*side*.84-across)*.5
		if shift.length()>.52:continue
		if lane(sim,e.a,e.va,-shift,e.cross) and lane(sim,e.b,e.vb,shift,e.cross):
			e.shift=shift
			return true
	return false

static func lane(sim,origin,velocity,shift,cross_time):
	var a=origin+velocity*(cross_time-.22)+shift
	var b=origin+velocity*(cross_time+.22)+shift
	return sim.level(a)>=0. and sim.level(b)>=0. and clear(sim,origin,a) and clear(sim,a,b) and clear(sim,b,origin+velocity*(cross_time+.48))

static func separate(p,e,clock):
	if e.shift==Vector2.ZERO:return
	var u=clock-e.start-LEAD-lost(e,clock)
	var blend=Social.pulse(u,BRAKE*.5 if e.delay>0. else -.18,e.cross-.22,e.cross+.22,e.cross+.48)
	p.target+=e.shift*blend*(-1. if p.id==e.first else 1.)

# Integral of the change in speed. Braking and starting each cost half a ramp.
static func lost(e,clock):
	if e==null or e.delay==0.:return 0.
	var t=clock-e.start-LEAD
	if t<=0.:return 0.
	if t<BRAKE:return t*t/(2.*BRAKE)
	if t<=e.delay:return t-BRAKE*.5
	var remaining=maxf(0.,e.delay+BRAKE-t)
	return e.delay-remaining*remaining/(2.*BRAKE)

static func stance(p,clock):
	var e=p.greeting
	var t=clock-e.start-LEAD
	var first=p.id==e.first
	var offset=(e.b-e.a)+(e.vb-e.va)*(t-lost(e,clock))
	if not first:offset=-offset
	var turn=0.
	if e.delay>0.:
		turn=Social.pulse(t,0.,BRAKE,e.delay,e.delay+BRAKE)
		p.motion.blend*=1.-turn
		p.dir=p.dir.slerp(offset.normalized(),turn)
		p.motion.turn=0.
	p.street_step=1.-turn
	p.street_look=clampf(-p.dir.angle_to(offset),-1.18,1.18)

static func action(p):
	var e=p.greeting
	if e.kind=="Chat":return "Chat"
	return e.left if e.first==p.id else e.right

static func sample(p,clock):
	var e=p.greeting
	var first=p.id==e.first
	var t=clock-e.start
	var cue=Social.sample(p,clock)
	var u=t-(0. if first else .22)
	var wave=action(p)=="Wave"
	if e.kind=="Chat":
		var talking=1.-p.street_step
		for key in ["speak","listen","reflect","nod"]:cue[key]*=talking
		cue.wave=0.
		cue.look=lerpf(p.street_look,cue.look,talking)
	else:
		cue.focus=Social.pulse(t,0.,.24,.91,PASS)
		cue.speak=0.
		cue.listen=0.
		cue.reflect=0.
		cue.nod=Social.pulse(u,.06,.28,.36,.66)*(1.47 if not wave else .64)
		cue.wave=Social.pulse(u,.03,.28,.73,1.12) if wave else 0.
		cue.sway=u*1.45
		cue.look=p.street_look
		# Baskets and watch lamps belong to the right hand.
		cue.wave_side=1 if p.motion.loaded or p.motion.patrol or p.act=="Buying" else -1
	return cue

# Step through real encounters, beginning just before the pair recognise one another.
func visit(sim):
	if events.is_empty():return false
	var desired=["Wave","Chat","Nod"][next_kind]
	for i in range(1,events.size()+1):
		var idx=(last_preview+i)%events.size()
		var e=events[idx]
		if e.kind!=desired or e.start<420.*6. or e.start>1100.*6.:continue
		var centre=(e.a+e.b)*.5
		var axis=e.a.direction_to(e.b)
		for sign_dir in [-1.,1.]:
			var eye=centre+axis.orthogonal()*sign_dir*4.2
			if sim.level(eye)<0. or not clear(sim,eye,centre) or not clear(sim,eye,e.a-e.va*LEAD) or not clear(sim,eye,e.b-e.vb*LEAD):continue
			sim.town.start_view(0)
			sim.town.player.position=Vector3(eye.x,.91,eye.y)
			var facing=(eye-centre).normalized()
			sim.town.yaw=atan2(facing.x,facing.y)-.17
			sim.town.pitch=-.185
			sim.seek((e.start-.45)/6.)
			sim.inspector.inspect_id(e.second if e.kind=="Wave" and e.left=="Nod" else e.first)
			last_preview=idx
			next_kind=(next_kind+1)%3
			return true
	return false

func verify(sim):
	var saved=sim.time
	var rate=sim.rate
	sim.rate=3
	var related={}
	var participants={}
	for e in events:
		related[e.tie]=related.get(e.tie,0)+1
		var a=sim.people[e.first]
		var b=sim.people[e.second]
		participants[a.id]=true
		participants[b.id]=true
		for clock in [e.start+.01,(e.start+e.end)*.5,e.end-.01]:
			sim.time=clock/6.
			sim.locate(a)
			sim.locate(b)
			assert(a.travel and b.travel and not a.in_house and not b.in_house and a.door<0 and b.door<0)
			assert(a.exchange==e and b.exchange==e and Social.partner(a)==b.id)
			assert(Social.speaker(a,clock)!=Social.speaker(b,clock))
			assert(is_finite(sample(a,clock).look) and is_finite(sample(b,clock).look))
			if e.delay>0. and clock==(e.start+e.end)*.5:
				assert(a.street_step==0. and b.street_step==0.)
				assert(a.dir.dot(b.dir)<-.98 and a.target.distance_to(b.target)>1.2)
				assert(a.routine==null and b.routine==null)
				assert(clear(sim,a.target,b.target))
		if e.shift!=Vector2.ZERO:
			for delta in [-.23,0.,.23]:
				sim.time=(e.start+LEAD+e.delay+e.cross+delta)/6.
				sim.locate(a)
				sim.locate(b)
				assert(a.target.distance_to(b.target)>.77)
		for p in [a,b]:
			sim.time=(e.end+.01)/6.
			sim.locate(p)
			assert(p.greeting==null and p.street_step==1.)
			assert(absf(lost(e,e.end)-e.delay)<.001)
	print("Street checks ",events.size()," pairs across ",participants.size()," residents ",related)
	for kind in ["Wave","Chat","Nod"]:
		var ok=visit(sim)
		assert(ok)
		var e=events[last_preview]
		assert(e.kind==kind)
		var when=e.start+(3.3 if kind=="Chat" else .64)
		sim.seek(when/6.)
		sim.inspector.update_readout()
		await sim.town.shot("greet-"+kind)
		for id in [e.first,e.second]:
			var p=sim.people[id]
			assert(p.greeting==e and sim.actors.has(id))
			var body=sim.actors[id]
			for bone in body.get_bone_count():assert(body.get_bone_global_pose(bone).is_finite())
			if action(p)=="Wave":
				var side=sample(p,when).wave_side
				var joint=sim.cast.indices.Hand_R if side<0 else sim.cast.indices.Hand_L
				assert(body.get_bone_global_pose(joint).origin.y>1.35)
			if action(p)=="Nod":assert(sample(p,e.start+.32+(.22 if id==e.second else 0.)).nod>1.)
		print("Street preview ",kind," ",e.tie," ",e.first," + ",e.second)
	next_kind=0
	last_preview=-1
	sim.inspector.close()
	sim.town.start_view(0)
	sim.seek(saved)
	sim.rate=rate
	await sim.night.speech.verify(sim)
