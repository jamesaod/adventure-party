extends Node3D
## One address can have both a household and a public ground floor.
const Fit=preload("res://storm_shopfit.gd")
var addresses={}
var by_key={}
var by_stop={}
var sites=[]
var sim
var browse=0
var index=-1
var checkout={}
var count=0
var testing="--business-check" in OS.get_cmdline_user_args()

func register(city,book):
	sim=city
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://storm_businesses.json"))
	assert(sim.points.size()==int(data.base),"Rebuild business appointments for this street plan")
	for i in sim.world.entries.size():
		addresses[i]={"lot":i,"homes":[],"business":null}
	for i in sim.people.size():addresses[int(sim.people[i].home)].homes.append(i)
	for q in data.points:
		sim.inside_nodes[sim.points.size()]=true
		sim.points.append(Vector2(q[0],q[1]))
	sites=data.businesses
	for s in sites:
		s.lot=int(s.lot)
		s.work=int(s.work)
		s.customer=int(s.customer)
		s.staff_ids=Array(PackedInt32Array(s.staff_ids))
		s.owner=s.staff_ids[0]
		by_key[s.key]=s
		addresses[s.lot].business=s
		for id in [s.work,s.customer]:
			by_stop[id]=s
			sim.room[id]=s.lot
			sim.facing[id]=sim.points[id].direction_to(Vector2(s.counter[0],s.counter[1]))
		s.stock=6 if s.kind=="Warehouse" else 12
		s.inputs=6
		s.sales=0
		s.production=0.
		s.made=0
		s.receipts=0
		s.pending=0
		s.sent=0
		if SUPPLIES.has(s.key):
			var rule=SUPPLIES[s.key]
			s.source=rule[0]
			s.supply=rule[1]
			s.bin=rule[2]
			s.minimum=rule[3]
			s.batch=rule[4]
			s[s.bin]=rule[5]
		s.present=-1
		s.open=false
		s.booked=false
	for c in data.changes:
		var p=sim.people[int(c.id)]
		var jobs=sim.town.home_book.jobs[int(c.id)]
		if c.role!=null:
			p.job=c.role
			if not by_key[c.business].staff_ids.has(int(c.id)):push_error("Unknown employee")
			if by_key[c.business].owner==int(c.id):p.work=by_key[c.business].work
		for patch in c.events:
			var j=int(patch[0])
			# An earlier walk home keeps the original absolute meal reservation.
			if jobs.has(str(j)):
				var shift=(p.day[j][0]-patch[1])*6.
				jobs[str(j)][1]+=shift
				jobs[str(j)][2]+=shift
			p.day[j]=[patch[1],book.routes.size(),patch[3]]
			book.routes.append(patch[2])
		if c.bed!=null:
			p.lodging=by_key[c.business].lot
			jobs[str(p.day.size()-1)]=c.bed
	print("Business register ",addresses.size()," addresses, ",sites.size()," businesses, ",data.changes.size()," schedules")

func furnish():
	var fit=Fit.new()
	add_child(fit)
	for s in sites:fit.build(sim,s)
	if testing:verify.call_deferred()

# Bulk orders are a separate inventory from counter sales. Each dispatch
# consumes one warehouse lot. Workshops reorder inputs, retailers their stock.
const SUPPLIES={
	"inn":["west","Provisions","stock",4,6,4],
	"cooper":["west","Oak staves","inputs",2,4,1],
	"tavern":["west","Ale","stock",5,6,5],
	"merchant":["east","Wares","stock",5,6,4],
	"baker":["east","Flour","inputs",2,3,2],
	"smith":["east","Iron","inputs",2,4,1]
}

func receive(dest):
	# Flour delivered to the market stalls stays there. The bakery now
	# receives flour only when a delivery reaches its own door.
	if dest<2:return
	var s=by_key.west if dest==2 else by_key.east
	s.receipts+=1
	s.stock+=1

func urgent(store):
	if store.stock<=0 or not store.open:return null
	var best=null
	var ratio=INF
	for s in sites:
		if s.get("source","")!=store.key or not s.open or s.pending>0:continue
		var amount=s[s.bin]
		if amount>s.minimum:continue
		var fraction=float(amount)/s.minimum
		if fraction<ratio:
			best=s
			ratio=fraction
	return best

func keeper(s):
	for id in s.staff_ids:
		var p=sim.people[id]
		if not p.travel and p.stop==s.work and p.act=="Working":return id
	return -1

func hours(s,t):
	if s.has("evening") and t>=s.evening[0] and t<s.evening[1]:return true
	return t>=s.opens and t<s.closes and (t<s.break_time[0] or t>=s.break_time[1])

func update(minutes):
	for s in sites:
		s.present=keeper(s)
		s.open=hours(s,sim.time) and s.present>=0
		var caption="OPEN" if s.open else "CLOSED"
		if minutes==0.:
			var near=sim.town.player.position.distance_squared_to(sim.town.entrances[s.lot].origin)<32.*32.
			s.interior.visible=not sim.town.overhead and (near or sim.town.room_id==s.lot)
		if s.sign.text!=caption:s.sign.text=caption
		s.lamp.visible=s.open and not sim.town.overhead
		if s.key=="inn":
			var guest=sim.people[int(s.lodger)]
			if guest.room==s.lot and guest.act in ["Sleeping","Checking in"]:s.booked=true
			elif guest.room!=s.lot:s.booked=false
		if not s.open or minutes<=0.:continue
		if s.key in ["smith","cooper","baker"] and s.inputs>0 and s.stock<18:
			s.production+=minutes
			if s.production>=18.:
				s.production-=18.
				s.inputs-=1
				s.stock+=3 if s.key=="baker" else 1
				s.made+=1
		for visit in s.visits:
			var p=sim.people[int(visit[0])]
			if p.idx!=int(visit[1]) or p.travel or p.stop!=s.customer or checkout.has(p.id):continue
			if sim.time<visit[2]+.25 or sim.time>=visit[3]:continue
			var room=s.key=="inn" and int(s.lodger)==p.id
			if not room and s.stock==0:continue
			if room:s.booked=true
			else:s.stock-=1
			checkout[p.id]=s.key
			s.sales+=1
			count+=1
		for i in s.display.size():s.display[i].visible=i<s.stock

func next_day():
	checkout.clear()

func tool(p):
	if p.travel or not by_stop.has(p.stop):return ""
	var s=by_stop[p.stop]
	if not s.open:return ""
	if p.stop==s.work and s.key in ["smith","cooper"]:return "Hammer" if s.key=="smith" else "Mallet"
	if p.stop==s.customer and checkout.has(p.id) and p.task=="":
		if s.key=="tavern":return "Tankard"
		if s.key=="baker":return "Bread"
	return ""

func work_pose(p,body,clock):
	if p.travel or not by_stop.has(p.stop):return
	var s=by_stop[p.stop]
	if not s.open:return
	if p.stop==s.work:
		var stroke=.5+.5*sin(clock*(3.95 if s.key=="smith" else 2.1))
		var tool_height=(1.39 if s.key=="smith" else 1.27)+stroke*.33
		var y=tool_height/body.scale.y if s.key in ["smith","cooper"] else 1.02+stroke*.14
		sim.cast.reach_hand(body,"_R",-1,Vector3(-.17,y,.50),.96)
		sim.cast.reach_hand(body,"_L",1,Vector3(.21,1.05,.49),.78)
	elif p.act!="Sleeping" and p.task=="":
		var hand=Vector3(-.23,1.08,.5)
		if s.key=="tavern":hand=hand.lerp(Vector3(-.03,1.46,.23),smoothstep(.45,.95,sin(clock*1.14)))
		sim.cast.reach_hand(body,"_R",-1,hand,.92)
	var held=body.get_child(3)
	if held.get_meta("kind","")!="":held.position=body.get_bone_global_pose(sim.cast.indices.Hand_R)*Vector3(-.09,0.,.016)

func reason(p):
	if not by_stop.has(p.stop):return ""
	var s=by_stop[p.stop]
	if p.stop==s.work:return "On shift at "+s.name+" as "+p.job.to_lower()+"."
	if s.key=="inn":return ("Staying in the guest room at " if p.id==int(s.lodger) else "Stopping for a meal at ")+s.name+"."
	return "Collecting "+s.item.to_lower()+" from "+s.name+"." if s.kind=="Warehouse" else "Visiting "+s.name+" for "+s.item.to_lower()+"."

func stamp(t):return "%02d:%02d"%[int(t)/60,int(t)%60]
func status():
	var town=sim.town
	if town.overhead:return ""
	var address=addresses.get(town.room_id if town.room_id>=0 else town.near_id)
	if address==null or address.business==null:return ""
	var s=address.business
	var breaks=s.break_time
	var hours_text=stamp(s.opens)+"–"+stamp(breaks[0])+"   "+stamp(breaks[1])+"–"+stamp(s.closes)
	if s.has("evening"):hours_text+="   "+stamp(s.evening[0])+"–"+stamp(s.evening[1])
	var inventory=s.item+" "+str(s.stock)
	if s.kind=="Warehouse":inventory="Lots %d   Dispatched %d"%[s.stock,s.sent]
	else:
		inventory="%s %d"%[s.supply,s[s.bin]]
		if s.bin=="inputs":inventory+="   %s %d"%[s.item,s.stock]
		if s.key=="inn":inventory+="   Room booked" if s.booked else "   Room available"
		if s.pending:inventory+="   +%d en route"%s.pending
		elif s[s.bin]<=s.minimum:inventory+="   Reorder due"
	return "\n%s   ·   %s   ·   %s    %s\n%s    %s   ·   %s   ·   Served %d"%[s.name,s.kind,s.sign.text,hours_text,"On duty" if s.open else "Owner",sim.people[s.present if s.open else s.owner].title,inventory,s.sales]

func visit(delta):
	index=posmod(index+delta,sites.size())
	var s=sites[index]
	var t=sim.town
	t.start_view(2)
	var e=sim.world.entries[s.lot]
	var p=sim.points[int(e[0])]
	var out=Vector2(e[3],e[4])
	var door=Vector2(e[1],e[2])
	# In tight lanes the nearest door can be across the street.
	for meters in [1.4,1.65,1.9,2.15,2.4]:
		var q=door+out*meters
		if not sim.street.clear(sim,p,q):break
		var closest=true
		for i in t.entrances.size():
			if i!=s.lot and t.v2(t.entrances[i].origin).distance_to(q)<meters+.08:
				closest=false
				break
		if not closest:break
		p=q
	t.player.position=Vector3(p.x,.91,p.y)
	t.yaw=atan2(out.x,out.y)
	t.pitch=atan2(.44,p.distance_to(door))
	sim.refresh()

func verify():
	while not sim.street_ready:await get_tree().process_frame
	var town=sim.town
	town.hud.hide()
	sim.rate=3
	var failures=[]
	for s in sites:
		var t=s.visits[1]
		sim.seek(t[2]+1.)
		var client=sim.people[int(t[0])]
		if not s.open or client.travel or client.stop!=s.customer:failures.append([s.key,"appointment",client.act,client.stop,s.open])
		update(.1)
		var total=s.sales
		update(.1)
		if not checkout.has(client.id) or s.sales!=total:failures.append([s.key,"sale"])
		visit(1)
		for frame in 3:await get_tree().physics_frame
		if town.near_id!=s.lot or not s.name in status():failures.append([s.key,"entry",town.near_id])
		if s.key in ["smith","tavern","baker"]:await town.shot(s.key+"-door")
		if s.key=="inn":
			town.hud.show()
			await town.shot("shop-guide")
			town.hud.hide()
		town.turn_door(s.lot,true)
		await get_tree().physics_frame
		var e=sim.world.entries[s.lot]
		var start=sim.points[int(e[0])]
		for route in [s.approach,s.staff]:
			var at=start
			for q in route:
				var next=Vector2(q[0],q[1])
				if not sim.street.clear(sim,at,next):failures.append([s.key,"blocked",at,next])
				at=next
		var counter=Vector3(s.counter[0],1.22,s.counter[1])
		var dir=Vector3(-s.counter[3],0,s.counter[2])
		var best=0.
		var pos=counter+dir
		for offset in [0.,.7,-.7,1.2,-1.2]:
			var axis=dir.rotated(Vector3.UP,offset)
			for j in range(10,38):
				var eye=counter+axis*(j*.1)
				if not sim.street.clear(sim,town.v2(counter+axis*.99),town.v2(eye)):break
				var score=j-absf(.95-absf(offset))*25.
				if score>best:
					best=score
					pos=eye
		pos.y=.91
		town.player.position=pos
		town.yaw=atan2(pos.x-counter.x,pos.z-counter.z)
		town.pitch=-.21
		sim.refresh()
		await town.shot("shop-"+s.key)
		print(s.name," lot ",s.lot," client ",client.id," served by ",s.present," stock ",s.stock)
		town.turn_door(s.lot,false)
		sim.seek(s.break_time[0]+2.)
		if s.open:failures.append([s.key,"lunch"])
		sim.seek(1385.)
		if s.open:failures.append([s.key,"closing"])
	var appointments=[]
	for s in sites:
		for t in s.visits:appointments.append([lerpf(t[2],t[3],.65),int(t[0]),s.key])
	next_day()
	count=0
	for s in sites:
		s.stock=6 if s.kind=="Warehouse" else 12
		s.sales=0
	appointments.sort()
	for stop in appointments:
		sim.seek(stop[0])
		update(.1)
		if checkout.get(stop[1])!=stop[2]:failures.append([stop,"unserved",sim.people[stop[1]].act])
	for s in [by_key.tavern,by_key.inn]:
		sim.seek(s.visits[-1][3]-2.)
		update(.1)
		if not s.open or s.present!=s.staff_ids[1]:failures.append([s.key,"evening"])
	sim.seek(1400.)
	var guest=sim.people[int(by_key.inn.lodger)]
	if not by_key.inn.booked or guest.task!="sleep" or guest.room!=by_key.inn.lot or guest.floor_y<3.:failures.append(["lodging",guest.task,guest.room,guest.floor_y])
	if not checkout.has(guest.id):failures.append("guest check-in")
	if count!=appointments.size():failures.append(["transactions",count])
	var original=by_key.baker.inputs
	var volume=by_key.west.stock
	receive(0)
	receive(2)
	if by_key.baker.inputs!=original or by_key.west.stock!=volume+1:failures.append("freight")
	town.start_view(2)
	var bed=guest.bed_frame
	var eye=bed*Vector3(0,1.63,1.96)
	town.player.position=eye-Vector3.UP*.76
	town.yaw=bed.basis.get_euler().y
	town.pitch=-.42
	sim.refresh()
	await town.shot("shop-guest")
	var room_y=guest.floor_y
	var room_no=guest.room
	sim.seek(600.)
	var batches=by_key.smith.made
	update(18.)
	if by_key.smith.made<=batches:failures.append("smith production")
	print("Occupied guest room ",guest.title," lot ",room_no," elevation ",room_y)
	town.start_view(0)
	sim.refresh()
	for j in 30:await get_tree().process_frame
	for enabled in [true,false,false,true]:
		visible=enabled
		for j in 10:await get_tree().process_frame
		var started=Time.get_ticks_usec()
		for j in 65:await get_tree().process_frame
		print("Market fittings ",enabled," ms/frame ",(Time.get_ticks_usec()-started)/65000.)
	print("Businesses checked ",sites.size()," visits ",count," failures ",failures)
	get_tree().quit(0 if failures.is_empty() else 1)

