extends RefCounted
## One conversation score per pair. The clock, not the actor pool, drives both sides.
const LENGTHS=[3.8,3.1,4.6,3.5,4.1,3.7,2.9,4.3]
var sessions=[]

func prepare(sim):
	var stops={}
	var tables={}
	for p in sim.people:
		p.exchanges={}
		p.exchange=null
		for j in p.day.size():
			var stop=p.day[j]
			if stop[2]=="Chatting":
				var track=int(stop[1])
				var node=sim.routes[track][-1]
				if not stops.has(node):stops[node]=[]
				var arrival=stop[0]*6.+sim.distances[track][-1]/p.speed
				stops[node].append([p,j,arrival,p.day[j+1][0]*6.])
			var use=p.routines.get(str(j))
			if use==null or use[0]!="eat":continue
			# Two seats face each other across the same table centre.
			var centre=use[3]+Vector3(sin(use[4]),0.,cos(use[4]))*.62
			var key=centre.snapped(Vector3.ONE*.02)
			if not tables.has(key):tables[key]=[]
			var approach=use[6][-1]/p.speed+.85
			tables[key].append([p,j,stop[0]*6.+use[1]+approach,stop[0]*6.+use[2]-approach])
	for pair in sim.world.meetings:
		for a in stops.get(int(pair[0]),[]):
			for b in stops.get(int(pair[1]),[]):pair_up(a,b,false)
	for seats in tables.values():
		for i in seats.size():
			for j in range(i+1,seats.size()):pair_up(seats[i],seats[j],true)

func pair_up(a,b,meal):
	var start=maxf(a[2],b[2])
	var end=minf(a[3],b[3])
	if end-start<4.:return
	var seed_id=(a[0].id*17+b[0].id*31+a[1])%97
	var entry={"first":a[0].id,"second":b[0].id,"start":start,"end":end,"meal":meal,"offset":seed_id}
	sessions.append(entry)
	for seat in [a,b]:
		var p=seat[0]
		if not p.exchanges.has(seat[1]):p.exchanges[seat[1]]=[]
		p.exchanges[seat[1]].append(entry)

func locate(p,clock):
	p.exchange=null
	if p.travel or p.stroll or not p.exchanges.has(p.idx):return
	for session in p.exchanges[p.idx]:
		if clock>=session.start and clock<session.end:
			p.exchange=session
			return

static func partner(p):
	return p.exchange.second if p.id==p.exchange.first else p.exchange.first

static func turn(session,clock):
	if session.get("kind","")=="Chat":
		# Keep the speaker's gesture and inspector in sync with the recorded
		# delivery. Consecutive phrases by one resident form a single turn.
		var i=0
		var start=session.start
		var who=session.lines[0].who
		for cue in session.lines:
			if cue.who==who:continue
			var switch_at=cue.time-.07
			if clock<switch_at:break
			who=cue.who
			i+=1
			start=switch_at
		var end=session.end
		for cue in session.lines:
			if cue.time-.07>clock and cue.who!=who:
				end=cue.time-.07
				break
		return Vector3(i,(clock-start)/(end-start),end-start)
	# Vary the lengths, but share the exact boundaries, including after a seek.
	var elapsed=clock-session.start
	var intro_turns=0
	if session.has("intro"):
		var start=0.
		for end in session.intro:
			if elapsed<end:return Vector3(intro_turns,(elapsed-start)/(end-start),end-start)
			start=end
			intro_turns+=1
		elapsed-=start
	var cycle=30. # Sum of LENGTHS, aligned to an even number of turns.
	var at=fposmod(elapsed,cycle)
	var index=0
	while index<7 and at>=LENGTHS[(index+session.offset)%8]:
		at-=LENGTHS[(index+session.offset)%8]
		index+=1
	var duration=LENGTHS[(index+session.offset)%8]
	return Vector3(intro_turns+index+floor(elapsed/cycle)*8.,at/duration,duration)

static func speaker(p,clock):
	var t=turn(p.exchange,clock)
	return (int(t.x)+p.exchange.offset)%2==(0 if p.id==p.exchange.first else 1)

static func pulse(t,a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func sample(p,clock):
	var session=p.exchange
	var timing=turn(session,clock)
	var u=timing.y
	var k=int(timing.x)+session.offset
	var lead=k%2==(0 if p.id==session.first else 1)
	var style=(k*3+int(k/2)+p.id)%5
	var local=clock-session.start
	var remaining=session.end-clock
	var focus=smoothstep(0.,.41,local)*smoothstep(0.,.53,remaining)
	var express=p.motion.expression
	var speaking=pulse(u,0.,.13,.68,.88)*minf(1.,express) if lead else 0.
	var listening=pulse(u,.13,.42,.78,.98) if not lead else 0.
	var emphasis=pulse(u,.09,.21,.31,.45)+.72*pulse(u,.44,.54,.59,.72)
	var response=pulse(u,.49,.58,.6,.69)+.6*pulse(u,.7,.76,.78,.89)
	var greeting=0.
	if not session.meal:
		var delay=0. if p.id==session.first else .52
		greeting=maxf(pulse(local-delay,.1,.45,1.,1.45),pulse(remaining+delay,.14,.61,1.12,1.62))
	var reflect=listening*focus*(1.-greeting) if style in [0,2,4] else 0.
	var side=1 if session.meal or (p.id+int(k/4))%2==0 else -1
	return {"focus":focus,"speak":speaking*focus,"listen":listening*focus,
		"reflect":reflect,"nod":(response if not lead else -.26*emphasis)*focus*express,
		"beat":emphasis*express,"style":style,"side":side,"wave":greeting*focus*minf(1.,express),
		"look":sin(local*.94+p.phase)*.09*p.motion.curiosity,"sway":sin(local*1.23+p.phase)}

static func hand(s,side,seated):
	var dominant=side==s.side
	var amount=s.speak if dominant else (s.speak*.76 if s.style==2 else 0.)
	var base=1. if seated else 1.25
	var target=Vector3(.29*side,base+.09*s.beat,.385+.15*s.beat)
	match s.style:
		0: # Sweep a hand out toward the square.
			target=Vector3((.24+.30*s.beat)*side,base+.15,.43)
		1: # Draw the hand to the chest then open it.
			target=Vector3((.11+.21*s.beat)*side,base+.16-.08*s.beat,.23+.29*s.beat)
		2:target=Vector3(side*(.34+.13*s.beat),base+.11+.08*s.beat,.4)
		3:target=Vector3(side*.19,base+.06+.22*s.beat,.46)
		4:target=Vector3(side*(.26-.20*s.beat),base+.17,.36+.14*s.beat)
	if s.reflect>0. and dominant:
		# A thoughtful pause, a small answering gesture or a hand at the waist.
		amount=s.reflect
		if s.style==0:target=Vector3(.056*side,1.265 if seated else 1.49,.205)
		elif s.style==2:target=Vector3(.26*side,base+.17,.38)
		else:target=Vector3(.235*side,1.05 if seated else 1.01,.11)
	elif seated:
		target.y+=.085
		target.z=minf(.45,target.z)
		target.x=clampf(target.x,-.31,.31)
	elif s.wave>0. and side==s.get("wave_side",-1):
		target=target.lerp(Vector3(side*(.41-.115*sin(s.sway*10.)),1.68,.32),s.wave)
		amount=maxf(amount,s.wave)
	return Vector4(target.x,target.y,target.z,amount)

func verify(sim):
	var meal_count=0
	var street_count=0
	var old=sim.rate
	sim.rate=3
	for session in sessions:
		var a=sim.people[session.first]
		var b=sim.people[session.second]
		for dt in [.5,session.end-session.start-.5]:
			var clock=session.start+dt
			sim.time=clock/6.
			sim.locate(a)
			sim.locate(b)
			assert(a.exchange==session and b.exchange==session and partner(a)==b.id)
			assert(speaker(a,clock)!=speaker(b,clock))
			assert(a.target.distance_to(b.target)<1.65 and a.dir.dot(b.dir)<-.98)
		if session.meal:meal_count+=1
		else:street_count+=1
	print("Conversations checked ",street_count," market and ",meal_count," shared meals")
	assert(street_count>0 and meal_count>=sim.families.shared)
	var pair=sim.people[663]
	var samples=[]
	var event=pair.exchanges[3][0]
	sim.seek((event.start+.05)/6.)
	sim.view_chat()
	assert(sim.town.v2(sim.town.player.position).distance_to(pair.target)<2.5)
	for j in 6:
		var clock=event.start+[.66,2.1,3.18,5.27,7.35,9.1][j]
		sim.seek(clock/6.)
		await sim.town.shot("chat-"+str(j))
		assert(sim.actors.has(pair.id) and sim.actors.has(event.second))
		var body=sim.actors[pair.id]
		samples.append(body.get_bone_global_pose(sim.cast.indices.Hand_R).origin)
		for id in [pair.id,event.second]:
			var actor=sim.actors[id]
			for bone in actor.get_bone_count():
				assert(actor.get_bone_global_pose(bone).is_finite())
	var travel=0.
	for pt in samples:travel=maxf(travel,samples[0].distance_to(pt))
	print("Greeting hand travel ",travel)
	assert(travel>.34)
	sim.seek((event.end+.2)/6.)
	assert(pair.exchange==null)
	sim.town.start_view(0)
	sim.rate=old
	sim.seek(600.)
