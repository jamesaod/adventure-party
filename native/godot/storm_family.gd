extends RefCounted
## Generated from stable home and resident IDs. Never consume the appearance RNG.
var homes={}
var shared=0
var apprentices=0
var shifted=0

func build(people,jobs):
	for p in people:
		var id=int(p.home)
		if not homes.has(id):homes[id]=[]
		homes[id].append(p.id)
		p.age=23+(p.id*29+id*7)%41
		p.kin={}
		p.meal_partner={}
		p.apprentice=false
		p.trade=p.job
	var bookings={}
	for p in people:
		for key in jobs[p.id]:
			var task=jobs[p.id][key]
			if task[0]!="eat":continue
			var seat=Vector3(task[3][0],task[3][1],task[3][2])
			if not bookings.has(seat):bookings[seat]=[]
			bookings[seat].append(p.day[int(key)][0]*6.+task[1])
	for id in homes:
		var members=homes[id]
		# The home planner fills both sides of each bed in this same order.
		var siblings=members.size()==2 and id%4==0
		var single_parent=members.size()==2 and id%4==2
		var parents=1 if single_parent else 2
		var eldest=0
		var names={}
		for i in members.size():
			var p=people[members[i]]
			p.family=members
			var base=p.title
			var count=names.get(base,0)
			p.title+=[""," II"," III"," IV"][count]
			names[base]=count+1
			if i<parents:continue
			p.age=19+(p.id+id*3)%9
			# Only a regular workshop day without late errands can end early.
			var last=p.day.size()-1
			var sleep=jobs[p.id].get(str(last))
			var supper=jobs[p.id].get(str(last-1))
			if p.day[last][0]==1350 and p.day[last-1][2]=="Supper" and p.job!="Courier" and sleep!=null and supper!=null:
				var bedtime=1215+int((id*13+p.id)%36)
				if p.day[last-1][0]*6.+supper[2]<bedtime*6.:
					p.age=14+(p.id+id)%4
					p.apprentice=true
					p.job="Apprentice "+p.trade.to_lower()
					p.height=.86+.018*(p.age-14)
					p.look[2]=""
					sleep[2]+=(p.day[last][0]-bedtime)*6.
					p.day[last][0]=bedtime
					apprentices+=1
			eldest=maxi(eldest,p.age)
		if members.size()>1:
			var age=eldest+22+id%12 if eldest else 26+id%32
			for j in parents:
				people[members[j]].age=age+(0 if j==0 else id%9-4)
		for a in members.size():
			for b in range(a+1,members.size()):
				var first=people[members[a]]
				var second=people[members[b]]
				if siblings or a>=parents:
					link(first,second,"Sibling","Sibling")
				elif b<parents:
					link(first,second,"Spouse","Spouse")
				else:
					link(first,second,"Child","Parent")
		coordinate(people,jobs,members,bookings)
	print("Households ",homes.size()," apprentices ",apprentices," shared suppers ",shared," adjusted ",shifted)

func link(a,b,ab,ba):
	a.kin[b.id]=ab
	b.kin[a.id]=ba

# Only delay a booked seat, never replace a path or move a departure. Protect
# every other sitting, including the next person on the same stool.
func coordinate(people,jobs,members,bookings):
	var meals=[]
	for id in members:
		var p=people[id]
		for key in jobs[id]:
			var j=int(key)
			var entry=jobs[id][key]
			if entry[0]!="eat" or p.day[j][2]!="Supper":continue
			var at=p.day[j][0]*6.
			var walk=0.
			for i in range(1,entry[5].size()):
				var a=entry[5][i-1]
				var b=entry[5][i]
				walk+=Vector3(a[0]-b[0],a[1]-b[1],a[2]-b[2]).length()/p.speed
			meals.append({"id":id,"index":j,"slot":entry,"seat":Vector3(entry[3][0],entry[3][1],entry[3][2]),"start":at+entry[1],"end":at+entry[2],"walk":walk+.78,"limit":p.day[j+1][0]*6.})
	meals.sort_custom(func(a,b):return a.start<b.start)
	for i in meals.size():
		var a=meals[i]
		var p=people[a.id]
		if not p.meal_partner.is_empty():continue
		var limit=a.limit-.1
		for other in bookings[a.seat]:
			if other>a.start:limit=minf(limit,other)
		for j in range(i+1,meals.size()):
			var b=meals[j]
			var q=people[b.id]
			if a.seat==b.seat or not q.meal_partner.is_empty():continue
			var wait=maxf(0.,b.start+b.walk-a.start-a.walk)
			if wait>75.*6. or a.end+wait>limit+.001:continue
			if minf(a.end+wait-a.walk,b.end-b.walk)-maxf(a.start+wait+a.walk,b.start+b.walk)<6.*6.:continue
			if wait>.001:
				a.slot[1]+=wait
				a.slot[2]+=wait
				shifted+=1
			p.meal_partner[a.index]=b.id
			q.meal_partner[b.index]=a.id
			shared+=1
			break

func verify(sim):
	var reverse={"Spouse":"Spouse","Sibling":"Sibling","Parent":"Child","Child":"Parent"}
	var chairs={}
	var matched=0
	var residents=0
	var saved=sim.time
	for p in sim.people:
		assert(p.kin.size()==p.family.size()-1)
		for id in p.kin:
			var other=sim.people[id]
			assert(other.home==p.home and id!=p.id and other.title!=p.title)
			assert(other.kin[p.id]==reverse[p.kin[id]])
			if p.kin[id]=="Parent":assert(other.age>=p.age+18)
		if p.apprentice:
			assert(p.age<18 and p.day[-1][0]<1260 and p.day[-1][2]=="Sleeping")
			assert(not p.trade.begins_with("Watch"))
		for key in p.routines:
			var job=p.routines[key]
			var j=int(key)
			var start=p.day[j][0]*6.
			var end=p.day[j+1][0]*6. if j+1<p.day.size() else (1440.+p.day[0][0])*6.
			assert(start+job[2]<=end+.001)
			if job[0]!="eat":continue
			if not chairs.has(job[3]):chairs[job[3]]=[]
			for slot in chairs[job[3]]:
				assert(start+job[1]>=slot.y-.005 or start+job[2]<=slot.x+.005)
			chairs[job[3]].append(Vector2(start+job[1],start+job[2]))
			if not p.meal_partner.has(j):continue
			var partner=sim.people[p.meal_partner[j]]
			sim.time=(start+job[1]+job[6][-1]/p.speed+10.)/6.
			sim.locate(p)
			sim.locate(partner)
			assert(partner.meal_partner[partner.idx]==p.id and p.room==partner.room)
			assert(p.rest>.95 and partner.rest>.95 and p.target.distance_to(partner.target)>1.)
			matched+=1
		residents+=1
	assert(matched==2*shared and shifted>0 and apprentices>0)
	sim.seek(saved)
	print("Verified household links ",residents," paired diners ",matched," seats ",chairs.size())

