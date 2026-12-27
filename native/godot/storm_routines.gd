extends RefCounted
## Indoor actions run within a stop in the existing day. Using elapsed distance
## keeps the same result after skipping time, leaving the district or midnight.
static func prepare(jobs,people):
	assert(jobs.size()==people.size())
	var landings={}
	for i in jobs.size():
		people[i].routines=jobs[i]
		for key in jobs[i]:
			var entry=jobs[i][key]
			var way=PackedVector3Array()
			var length=PackedFloat32Array()
			for q in entry[5]:
				var v=Vector3(q[0],q[1],q[2])
				if way.size()>0 and v.distance_to(way[-1])<.0001:continue
				length.append(0. if way.is_empty() else length[-1]+way[-1].distance_to(v))
				way.append(v)
			entry[3]=Vector3(entry[3][0],entry[3][1],entry[3][2])
			entry[5]=way
			entry.append(length)
			if entry[0]!="sleep":continue
			# Reserve the entrance to the stairs in both directions. A shorter
			# rest window leaves the street schedule and meal bookings intact.
			var home=int(people[i].get("lodging",people[i].home))
			if not landings.has(home):landings[home]=[]
			var start=people[i].day[int(key)][0]*6.
			for j in range(1,way.size()):
				if way[j].y-way[j-1].y<1.:continue
				var offset=length[j-1]/people[i].speed
				for side in [1,2]:
					var shift=1. if side==1 else -1.
					var at=start+entry[side]+offset*shift
					var busy=landings[home]
					while busy.any(func(t):return absf(wrapf(t-at,-4320.,4320.))<8.):
						at+=shift*8.5
						entry[side]+=shift*8.5
					busy.append(at)
				break
			assert(entry[2]-entry[1]>2.*length[-1]/people[i].speed+4.)
static func update(p,elapsed):
	var use=p.routine
	if use==null or elapsed<use[1] or elapsed>=use[2]:return
	var to=elapsed-use[1]
	var back=use[2]-elapsed
	var seconds=minf(to,back)
	var path=use[5]
	var lengths=use[6]
	var distance=seconds*p.speed
	var at=path[-1]
	p.task=use[0]
	p.returning=back<to
	if distance<lengths[-1]:
		var j=clampi(lengths.bsearch(distance),1,path.size()-1)
		var delta=path[j]-path[j-1]
		at=path[j-1]+delta.normalized()*(distance-lengths[j-1])
		p.dir=Vector2(delta.x,delta.z).normalized()*(-1. if p.returning else 1.)
		p.stroll=true
		p.gait=p.motion.phase(distance,lengths[-1],true,p.returning)
		if absf(delta.y)>1.:
			# Seventeen treads per flight, with a small lift on each step.
			var rise=(at.y-path[j-1].y)*17./delta.y
			at.y+=.07*sin(fmod(rise,1.)*PI)
			p.motion.stairs=true
			p.motion.blend=0.
			p.gait=rise*PI
	else:
		var sleeping=p.task=="sleep"
		var settle=seconds-lengths[-1]/p.speed
		if sleeping:
			# Symmetric so waking and dressing stay inside the reserved slot.
			p.change=settle
			p.bend=smoothstep(.38,1.4,settle)*(1.-smoothstep(1.7,2.54,settle))
			settle-=2.65
		var progress=clampf(settle/(1.7 if sleeping else .78),0.,1.)
		var facing=Vector2(sin(use[4]),cos(use[4]))
		p.dir=facing
		at=at.lerp(use[3],smoothstep(0.,.87,progress))
		p.rest=smoothstep(.19,1.,progress)
		p.stroll=progress>0. and progress<.45
		p.gait=progress*TAU
	p.target=Vector2(at.x,at.z)
	p.floor_y=at.y
static func label(p):
	if p.task=="" and p.act=="Sleeping":return "At home"
	if p.task=="" or p.travel:return ("Walking / " if p.travel else "")+p.act
	if p.change>=0. and p.change<2.65:return "Getting dressed" if p.returning else "Getting ready for bed"
	if p.stroll:return "Returning" if p.returning else "Going to "+{"sleep":"bed","desk":"the desk","eat":"the table"}[p.task]
	if p.task=="eat":return "Eating "+p.act.to_lower()
	return "At the desk" if p.task=="desk" else "Sleeping"
