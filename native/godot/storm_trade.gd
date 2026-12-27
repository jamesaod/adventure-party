extends Node3D
## Two merchant vessels share a single berth. A consignment follows the
## same two mesh instances from the ship through both signed receipts.
const Goods=preload("res://storm_goods.gd")
const UP=Vector3.UP
const TURN=24.
const RUN=160.
const CIRCUIT=2.*RUN+TAU*TURN
const BERTH=83.86
const PIER=Vector3(30.85,.13,3.86)
const PICKUP=Vector2(-.44,3.12)
const LOTS=3
var goods=Goods.new()
var delivery=preload("res://storm_delivery.gd").new()
var ships=[]
var berthed=null
var jobs=[]
var road
var clock=0.
var orders=0
var loaded=0
var visits=0
var departures=0
var loading=null
var browse=false
var display=false
var view=-1
var enabled=true
var market_open=true
var stage="Inbound"
var cargo_stop=0.
var occupied=[]
var receipts=[]
var sim
var blocked=[]
var checking="--trade-check" in OS.get_cmdline_user_args()

func setup(city):
	sim=city
	road=sim.freight
	add_child(goods)
	goods.setup(sim)
	cargo_stop=stop_at(PICKUP)
	delivery.setup(self)
	for b in sim.fleet.merchants:
		b.merchant=true
		b.wash=0.
		b.distance=-34. if ships.is_empty() else -CIRCUIT*.5
		b.speed=2.35
		b.unloaded=0
		b.batches=[]
		ships.append(b)
		manifest(b)
		for end in [-1.,1.]:
			sim.fleet.belay(sim,b,Vector3(33.83,0.,4.-end*1.13),end,-1.,true)
		for line in b.lines:
			for piece in line[2]:piece.hide()
	for team in road.teams:
		jobs.append({"team":team,"stop":cargo_stop,"step":0,"age":0.,"cargo":[],"dest":0})
	# Short test runs that explicitly exercise free running keep using the
	# same road and teams without assigning an order.
	enabled=not road.testing
	sail(0.)
	if checking:verify.call_deferred()

func stop_at(point):
	var best=INF
	var at=0.
	for i in range(1,road.route.size()):
		var a=road.route[i-1]
		var q=Geometry2D.get_closest_point_to_segment(point,a,road.route[i])
		if q.distance_squared_to(point)<best:
			at=road.cumulative[i-1]+q.distance_to(a)
			best=q.distance_squared_to(point)
	return fposmod(at+2.93,road.length_m)

func manifest(b):
	for k in LOTS:
		var pair=[]
		for i in 2:
			var piece=goods.package(i)
			piece.reparent(b.node,false)
			piece.position=Vector3(-b.beam*.53+(i-.5)*.59,b.deck,(k-1)*.79)
			pair.append(piece)
		b.batches.append(pair)

# This inner circuit is separate from the outer traffic lane.
func channel(m):
	var s=fposmod(m+BERTH,CIRCUIT)
	if s<RUN:return Vector3(38.4,0,s-80.)
	s-=RUN
	if s<PI*TURN:return Vector3(62.4-TURN*cos(s/TURN),0,80.+TURN*sin(s/TURN))
	s-=PI*TURN
	if s<RUN:return Vector3(86.4,0,80.-s)
	s-=RUN
	return Vector3(62.4+TURN*cos(s/TURN),0,-80.-TURN*sin(s/TURN))

func sail(dt):
	clock+=dt
	market_open=sim.time>=410. and sim.time<1050.
	for b in ships:
		var front=ships[1] if b==ships[0] else ships[0]
		var gap=fposmod(front.distance-b.distance,CIRCUIT)
		var limit=maxf(0.,gap-60.)
		if b.distance<0.:limit=minf(limit,-b.distance)
		if b==berthed:limit=0.
		var speed=minf(2.75,sqrt(1.12*limit))
		b.speed=move_toward(b.speed,speed,dt*.65)
		var step=minf(limit,dt*b.speed)
		b.distance+=step
		if step==limit:b.speed=0.
		if b.distance>CIRCUIT*.5:
			b.distance-=CIRCUIT
			b.unloaded=0
			manifest(b)
		if b.distance==0. and berthed==null and b.unloaded<LOTS:
			berthed=b
			visits+=1
			for line in b.lines:
				for piece in line[2]:piece.show()
		b.wash=b.speed/2.75
		b.at=channel(b.distance)
		var dir=channel(b.distance+1.)-channel(b.distance-1.)
		b.yaw=atan2(dir.x,dir.z)

func distance_left(team):
	if not enabled:return INF
	var job=jobs[team.number]
	if job.step==0 and not market_open and job!=loading:return INF
	# A closed destination stays on the manifest for the next lap.
	if job.step==4 and job.age==0. and not job.shop.open:return INF
	var delta=fposmod(job.stop-team.travel,road.length_m)
	return 0. if delta<.001 or delta>road.length_m-.001 else delta

func at_stop(job):
	return distance_left(job.team)==0. and job.team.speed==0.

func transfer(dt):
	if not enabled or dt<=0.:return
	if loading==null:
		if berthed!=null and berthed.unloaded==LOTS:
			for line in berthed.lines:
				for piece in line[2]:piece.hide()
			berthed=null
			departures+=1
		stage="Inbound" if berthed==null else ("Waiting for cart" if market_open else "Moored overnight")
		if berthed!=null and market_open:
			for job in jobs:
				if job.step==0 and at_stop(job) and clock>=return_until[0]:
					loading=job
					job.dest=orders%2
					orders+=1
					job.order=orders
					job.ship=berthed.kind
					job.age=-4.
					job.cargo=berthed.batches.pop_front()
					for piece in job.cargo:
						piece.reparent(goods,true)
						piece.set_meta("order",orders)
					break
	if loading!=null:load_team(loading,dt)
	var busy=[]
	for job in jobs:
		delivery.offer(job)
		if job.step>=3:
			delivery.advance(job,dt,busy)
		elif job.step>0:
			if at_stop(job):
				busy.append(job.dest+(job.step-1)*2)
				deliver(job,dt)
			else:
				for i in range(job.step-1,2):job.cargo[i].global_position=bed(job.team,i)
	for i in 4:
		if i in busy:continue
		if market_open:
			var idle=rest_spot(i)
			idle.y=sim.level(sim.town.v2(idle))
			goods.show_worker(i+2,idle,(goods.bays[i]-idle).slide(UP).normalized(),0.,clock,false,false)
		else:goods.crew[i+2].actor.hide()
	# Longshoremen walk back to the head of the pier after the cart leaves.
	if loading==null or loading.age<8.:
		for i in 2:
			if clock<return_until[i]:
				porter(i,(return_until[i]-clock)/20.,true)
			elif market_open:porter(i,0.,true)
			else:goods.crew[i].actor.hide()
	occupied.clear()
	for w in goods.crew:
		if w.actor.visible:occupied.append(sim.town.v2(w.actor.position))

func rest_spot(i):
	if i<2:return goods.bays[i].slide(UP)+Vector3(.76 if i==0 else -.76,0,.26)
	return goods.bays[i].slide(UP)+goods.sideways[i].cross(UP)*.81

func avoid(crowd,w,p):
	if w.fixed or p.in_house or p.door>=0:return
	for at in occupied:
		var delta=w.pos-at
		if delta.length_squared()>=.49:continue
		if delta.is_zero_approx():delta=Vector2.RIGHT
		w.pos=crowd.constrain_offset(w,at+delta.normalized()*.7)

func bed(team,i):
	return team.load_bed.to_global(Vector3((i-.5)*.55,.72,-.41))

var return_until=[0.,0.]
func porter(i,t,back):
	var x=lerpf(30.36,.82,t)
	var z=lerpf(4.,4.54,clampf((30.-x)/17.,0.,1.))
	z=lerpf(3.15,z,smoothstep(2.,11.5,x))
	z+=(i-.5)*.78
	var y=.11 if x>12.7 else sim.level(Vector2(x,z))
	return goods.show_worker(i,Vector3(x,y,z),Vector3.RIGHT if back else Vector3.LEFT,29.54*(1.-t if back else t),clock,t>0. and t<1.,not back)

func load_team(job,dt):
	job.age+=dt
	var t=job.age
	var start=berthed.node.to_global(Vector3(-berthed.beam*.53,berthed.deck,(berthed.unloaded-1)*.79))
	var top=start
	top.y=3.48
	var center=start.lerp(top,smoothstep(.4,2.8,t))
	center=center.lerp(Vector3(PIER.x,3.48,PIER.z),smoothstep(2.8,6.,t))
	center=center.lerp(PIER,smoothstep(6.,8.6,t))
	var hook=center+UP*1.05
	hook.y+=2.25*smoothstep(8.6,10.3,t)
	# Return the empty tackle above the next pair before lowering to the deck.
	if t<0.:
		var raised=top+UP*1.05
		hook=(PIER+UP*3.3).lerp(raised,smoothstep(-4.,-1.9,t)).lerp(hook,smoothstep(-1.9,0.,t))
	goods.hoist(hook)
	if t<0.:stage="Lowering tackle"
	elif t<8.6:stage="Hoisting cargo"
	elif t<30.:stage="Carrying ashore"
	else:stage="Loading cart"
	for i in 2:
		var pkg=job.cargo[i]
		var offset=Vector3((i-.5)*.59,0,0).lerp(Vector3(0,0,(i-.5)*.78),smoothstep(3.,6.,t))
		pkg.position=center+offset
		goods.sling(i,pkg.position,hook,t>=0. and t<8.65)
		if t>=8.:
			var progress=clampf((t-10.)/20.,0.,1.)
			var hand=porter(i,progress,false)
			pkg.position=pkg.position.lerp(hand,smoothstep(8.6,10.,t)).lerp(bed(job.team,i),smoothstep(30.,31.5,t))
	if t<31.5:return
	berthed.unloaded+=1
	loaded+=1
	job.step=1
	job.age=0.
	job.stop=stop_at(Vector2(PICKUP.x,goods.bays[job.dest].z))
	for i in 2:return_until[i]=clock+20.
	loading=null

func deliver(job,dt):
	var i=job.step-1
	var dest=job.dest+i*2
	var start=bed(job.team,i)
	var target=goods.slot(dest)
	var direction=(target-start).slide(UP).normalized()
	var from=job.team.rear
	var axis=Vector3(job.team.forward.x,0,job.team.forward.y)
	var sideways=UP.cross(axis)
	sideways*=signf(sideways.dot(direction))
	var origin=Vector3(from.x,0,from.y)+sideways*1.17
	var finish=rest_spot(dest)
	if checking and job.age==0. and not sim.street.clear(sim,sim.town.v2(origin),sim.town.v2(finish)):
		blocked.append([dest,origin,finish])
	var seconds=maxf(.5,origin.distance_to(finish)/1.4)
	job.age+=dt
	var s=job.age-seconds
	var f=clampf((s-.95)/seconds,0.,1.)
	var p=origin.lerp(finish,-s/seconds if s<0. else f)
	p.y=sim.level(sim.town.v2(p))
	var go=(finish-origin).normalized()
	var heading=-go if s<0. else -sideways if s<.86 else go if f<1. else (target-p).slide(UP).normalized()
	var hand=goods.show_worker(2+dest,p,heading,job.age*1.4,clock,s<0. or (f>0. and f<1.),s>=0.)
	job.cargo[i].position=start.lerp(hand,smoothstep(.15,.92,s)).lerp(target,smoothstep(seconds+1.,seconds+2.,s))
	if s<seconds+2.:return
	assert(job.cargo[i].get_meta("order")==job.order)
	if checking:receipts.append([job.order,dest,job.team.number,job.ship])
	goods.receive(dest,job.cargo[i])
	sim.business.receive(dest)
	job.age=0.
	if i==0:
		job.step=2
		job.stop=delivery.stops[dest]
	else:
		job.cargo=[]
		if sim.business.urgent(delivery.store(dest))!=null:job.step=3
		else:delivery.release(job)

func status():
	if not display:return ""
	var loads=[]
	for job in jobs:
		var name=["Quay","Market","Warehouse","Collecting","Delivery"][job.step]
		if job.has("shop"):name=job.shop.supply+" → "+job.shop.name
		loads.append("%d  %s"%[job.team.number+1,name])
	return "\n%s    %s    •    %s     |     Market %d    Stores %d    Delivered %d"%[berthed.kind if berthed!=null else "Harbor",stage,"    ".join(loads),goods.received[0]+goods.received[1],goods.received[2]+goods.received[3],delivery.completed]

func visit(city):
	view=(view+1)%6
	if view==5:
		display=false
		return
	display=true
	var pos=Vector3(23.,.92,4.95)
	var aim=Vector3(34.,1.23,3.86)
	if view==1:
		pos=Vector3(-3.8,.91,1.2)
		aim=Vector3(-.4,1.16,3.55)
	elif view==2:
		pos=Vector3(-4.6,.91,11.56)
		aim=Vector3(-5.25,.96,8.65)
	elif view>=3:
		aim=goods.bays[view-1]+UP
		var e=city.world.entries[city.business.by_key.west.lot if view==3 else city.business.by_key.east.lot]
		pos=aim+Vector3(e[3],0,e[4])*5.+goods.sideways[view-1]*2.
		pos.y=.91
	var town=city.town
	town.start_view(2)
	town.player.position=pos
	var delta=pos+UP*.76-aim
	town.yaw=atan2(delta.x,delta.z)
	town.pitch=-asin(delta.normalized().y)
	city.refresh()

func capture(label):
	var rate=sim.rate
	sim.rate=3
	await sim.town.shot(label)
	sim.rate=rate

func verify():
	while not sim.street_ready:await get_tree().process_frame
	var town=sim.town
	town.hud.hide()
	visit(sim)
	sim.rate=1
	await capture("inbound")
	var snaps={}
	var min_gap=INF
	var deadline=clock+545.
	var done={}
	
	while clock<deadline:
		await get_tree().process_frame
		if clock>55.:sim.rate=2
		if receipts.size()>=12 and departures>=2:break
		min_gap=minf(min_gap,ships[0].at.distance_to(ships[1].at))
		if loading!=null:
			if loading.age>4. and not snaps.has("crane"):
				snaps.crane=true
				await capture("crane")
			if loading.age>11. and not snaps.has("cargo"):
				snaps.cargo=true
				await capture("cargo")
			if loading.age>24. and not snaps.has("pickup"):
				snaps.pickup=true
				visit(sim)
		if loaded>0 and not snaps.has("loaded"):
			snaps.loaded=true
			await capture("loaded")
		for job in jobs:
			if job.step==1 and job.dest==0 and job.age>8.5 and not snaps.has("baker"):
				snaps.baker=true
				view=1
				visit(sim)
				await capture("baker")
			if job.step==2 and job.age>3. and not snaps.has("stores"+str(job.dest)):
				snaps["stores"+str(job.dest)]=true
				view=2+job.dest
				visit(sim)
				await capture("stores"+str(job.dest))
				town.start_view(0)
	sim.rate=3
	for i in 2:
		var a=Vector2(30.55,4.+(i-.5)*.78)
		for x in [13.,2.,1.01]:
			var b=Vector2(x,(4.54 if x==13. else 3.15)+(i-.5)*.78)
			if not sim.street.clear(sim,a,b):blocked.append([a,b])
			a=b
	print("Visits ",visits," departed ",departures," loaded ",loaded," stock ",goods.received," gap ",min_gap," blocked ",blocked," snaps ",snaps)
	for job in jobs:print("Team ",job.team.number," step ",job.step," travel ",job.team.travel," stop ",job.stop," speed ",job.team.speed)
	var teams={}
	for ticket in receipts:
		var id=ticket[0]
		if not done.has(id):done[id]=[]
		done[id].append(ticket[1])
		teams[ticket[2]]=true
	print("Signed receipts ",done)
	var ok=departures>=2 and goods.received.min()>=3 and teams.size()==3 and blocked.is_empty() and min_gap>40.
	for id in range(1,7):
		var side=(id-1)%2
		if done.get(id,[])!=[side,side+2]:ok=false
	var register=sim.business.by_key
	var received=[register.west.receipts,register.east.receipts]
	print("Business intake ",received)
	ok=ok and received==[goods.received[2],goods.received[3]]
	var frozen=clock
	var before=ships[0].at
	for k in 5:await get_tree().process_frame
	ok=ok and frozen==clock and before==ships[0].at
	# After closing time a moored ship must hold its remaining cargo until morning.
	sim.seek(1080.)
	sim.rate=2
	var night_orders=orders
	var until=clock+50.
	while clock<until:await get_tree().process_frame
	ok=ok and orders==night_orders and not market_open
	sim.seek(420.)
	until=clock+280.
	while orders==night_orders and clock<until:await get_tree().process_frame
	ok=ok and market_open and orders>night_orders
	print("Orders at close ",night_orders," after reopening ",orders)
	print("Trade checks passed ",ok)
	get_tree().quit(0 if ok else 1)
