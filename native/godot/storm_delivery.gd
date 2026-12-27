extends RefCounted
## Last leg of the existing one-way cart circuit. A team can load on
## its return from the port or collect a waiting order on an empty pass.
const U=Vector3.UP
const AXLE=2.93
const PACE=1.4
var trade
var sim
var goods
var road
var stops=[]
var drops={}
var completed=0
var checking="--delivery-check" in OS.get_cmdline_user_args()
var logbook=[]

func setup(owner):
	trade=owner
	sim=owner.sim
	goods=owner.goods
	road=owner.road
	for i in 2:
		stops.append(fposmod(trade.stop_at(sim.town.v2(goods.bays[2+i]))+2.2,road.length_m))
	var id=6
	for s in sim.business.sites:
		if not s.has("source"):continue
		var e=sim.world.entries[s.lot]
		var door=Vector2(e[1],e[2])
		drops[s.key]={"outside":sim.points[int(e[0])],"inside":door-Vector2(e[3],e[4])*1.56,"worker":id}
		id+=1

func plan():
	# Sweep both sides of the actual curved road. Stop slightly past
	# the door where possible, leaving the entrance and horse clear.
	for key in drops:
		var drop=drops[key]
		var threshold=drop.outside
		var nearest=trade.stop_at(threshold)
		var best=INF
		for j in range(-20,21):
			var stop=fposmod(nearest+j*.5,road.length_m)
			var at=road.point_at(stop-AXLE)
			var tangent=road.point_at(stop-AXLE-.88).direction_to(road.point_at(stop-AXLE+.88))
			var side=tangent.orthogonal()
			if side.dot(threshold-at)<0:side=-side
			var start=at+side*1.15
			var delta=threshold-start
			# Approach from behind the vehicle, never across the traces.
			if delta.dot(tangent)>.12 or (threshold-at).dot(side)<.52:continue
			var cost=delta.length()+absf(j*.5-1.85)*.61
			if cost>=best or not sim.street.clear(sim,start,threshold):continue
			best=cost
			drop.stop=stop
			drop.start=start
			drop.side=side
			drop.distance=delta.length()+threshold.distance_to(drop.inside)
		if not drop.has("stop"):push_error("No accessible receiving stop for "+key)
	if checking:verify.call_deferred()

func store(i):
	return sim.business.by_key.west if i==0 else sim.business.by_key.east

func offer(job):
	# Only divert before reaching the quay. Never bypass a ship loading.
	if job.step!=0 or not trade.market_open or job==trade.loading:return
	for i in 2:
		var remaining=fposmod(stops[i]-job.team.travel,road.length_m)
		if remaining<3. or remaining>8.:continue
		var s=sim.business.urgent(store(i))
		if s!=null and drops[s.key].has("stop"):
			job.step=3
			job.dest=i
			job.stop=stops[i]
			job.age=0.
			return

func release(job):
	job.step=0
	job.age=0.
	job.stop=trade.cargo_stop
	job.cargo=[]
	job.erase("shop")

func advance(job,dt,busy):
	if job.step==3:
		if not trade.at_stop(job):return
		var origin=store(job.dest)
		var bay=job.dest+2
		if job.age==0.:
			# Recheck once parked. A different team may have filled the order.
			var s=sim.business.urgent(origin)
			if s==null or not drops[s.key].has("stop"):
				release(job)
				return
			origin.stock-=1
			origin.sent+=1
			s.pending=s.batch
			job.shop=s
			job.cargo=[goods.dispatch(bay,s.supply)]
			job.pickup=job.cargo[0].position
			if checking:logbook.append(["pickup",s.key,job.team.number,origin.key,origin.stock])
		busy.append(bay)
		load_cart(job,dt,bay)
	elif job.step==4:
		job.cargo[0].global_position=trade.bed(job.team,0)
		if trade.at_stop(job):unload(job,dt)

func load_cart(job,dt,bay):
	var from=trade.rest_spot(bay)
	var target=trade.bed(job.team,0)
	var side=job.team.load_bed.basis.x
	if side.dot(from-target)<0.:side=-side
	var to=job.team.load_bed.position.slide(U)+side*1.17
	var seconds=maxf(.5,from.distance_to(to)/PACE)
	job.age+=dt
	var t=job.age
	var fraction=clampf((t-.85)/seconds,0.,1.)
	var returning=t>seconds+1.85
	if returning:fraction=clampf(1.-(t-seconds-1.85)/seconds,0.,1.)
	var at=from.lerp(to,fraction)
	at.y=sim.level(sim.town.v2(at))
	var heading=from.direction_to(to)
	if returning:heading=-heading
	elif fraction==1.:heading=-side
	var hand=goods.show_worker(2+bay,at,heading,t*PACE,trade.clock,fraction>0. and fraction<1.,not returning)
	var piece=job.cargo[0]
	piece.position=job.pickup.lerp(hand,smoothstep(0.,.85,t)).lerp(target,smoothstep(seconds+.85,seconds+1.85,t))
	if t<seconds*2.+1.85:return
	job.stop=drops[job.shop.key].stop
	job.step=4
	job.age=0.

func unload(job,dt):
	var s=job.shop
	var d=drops[s.key]
	var town=sim.town
	# Request the door through the resident door controller. Hold the
	# cargo on the cart until the door has really finished swinging.
	if job.age==0.:job.age=.001
	if not town.leaves[s.lot].has_meta("opened") or town.door_motion.has(s.lot):
		if job.age>.001:job.cargo[0].position=job.held
		return
	job.age+=dt
	var trip=d.distance/PACE
	var t=job.age
	var loaded=t>=trip
	var distance=clampf((trip-t if not loaded else t-trip-1.)*PACE,0.,d.distance)
	var length=d.start.distance_to(d.outside)
	var pt=d.start.move_toward(d.outside,distance)
	var dir=d.start.direction_to(d.outside)
	if distance>=length:
		pt=d.outside.move_toward(d.inside,distance-length)
		dir=d.outside.direction_to(d.inside)
	if not loaded:dir=-dir
	elif t<trip+.92:dir=-d.side
	var y=.104 if distance>=length else sim.level(pt)
	var pos=Vector3(pt.x,y,pt.y)
	var hand=goods.show_worker(d.worker,pos,Vector3(dir.x,0,dir.y),t*PACE,trade.clock,distance>0. and distance<d.distance,loaded)
	var piece=job.cargo[0]
	piece.position=trade.bed(job.team,0).lerp(hand,smoothstep(trip+.08,trip+.94,t))
	job.held=piece.position
	if t<2.*trip+1.:return
	var before=s[s.bin]
	s[s.bin]+=s.pending
	s.pending=0
	s.receipts+=1
	completed+=1
	if checking:logbook.append(["received",s.key,job.team.number,before,s[s.bin],piece.position])
	piece.queue_free()
	goods.crew[d.worker].actor.hide()
	release(job)

func look_at_stop(job,s,label):
	var town=sim.town
	var d=drops[s.key]
	var e=sim.world.entries[s.lot]
	var door=Vector2(e[1],e[2])
	var out=Vector2(e[3],e[4])
	var tangent=out.orthogonal()
	var q=d.outside
	var best=-INF
	for offset in [-4.5,4.5,-3.25,3.25,-2.,2.]:
		for z in [1.4,2.4,3.5,4.6]:
			var candidate=door+out*z+tangent*offset
			if not sim.street.clear(sim,d.outside,candidate):continue
			if Geometry2D.get_closest_point_to_segment(candidate,job.team.base,job.team.rear).distance_to(candidate)<1.35:continue
			var score=candidate.distance_to(job.team.base)-absf(offset)*.7-absf(z-3.)*.35
			if score>best:
				q=candidate
				best=score
	var body=goods.crew[d.worker].actor.position
	var at=sim.town.v2(body).lerp(door,.19)
	town.start_view(2)
	town.player.position=Vector3(q.x,.91,q.y)
	town.yaw=atan2(q.x-at.x,q.y-at.y)
	town.pitch=-.122
	sim.refresh()
	await trade.capture(label)
	town.start_view(4)

func verify():
	var town=sim.town
	town.hud.hide()
	town.start_view(4)
	var errors=[]
	var book=sim.business
	var shop=book.by_key
	sim.rate=3
	sim.seek(600.)
	for key in drops:
		var d=drops[key]
		if not d.has("stop"):
			push_error("Missing curb for "+key)
			sim.get_tree().quit(1)
			return
		var site=shop[key]
		town.turn_door(site.lot,true)
		await sim.get_tree().physics_frame
		if not sim.street.clear(sim,d.start,d.outside) or not sim.street.clear(sim,d.outside,d.inside):errors.append([key,"blocked porter"])
		town.turn_door(site.lot,false)
		print(key," carry ",snappedf(d.distance,.1)," m")
	for i in 2:
		var depot=store(i)
		var initial=depot.stock
		depot.stock=0
		if book.urgent(depot)!=null:errors.append("empty warehouse")
		depot.stock=initial
		var amounts={}
		for key in drops:
			var s=shop[key]
			amounts[key]=s[s.bin]
			s[s.bin]=s.minimum+1
		if book.urgent(depot)!=null:errors.append("no demand")
		var target=shop.tavern if i==0 else shop.baker
		target[target.bin]=0
		if book.urgent(depot)!=target:errors.append("priority")
		target.pending=target.batch
		if book.urgent(depot)!=null:errors.append("duplicate reservation")
		target.pending=0
		for key in drops:shop[key][shop[key].bin]=amounts[key]
	sim.seek(1360.)
	if book.urgent(shop.west)!=null or book.urgent(shop.east)!=null:errors.append("closed depot")
	sim.seek(600.)
	var initial={}
	for key in drops:initial[key]=shop[key][shop[key].bin]
	sim.rate=2
	var deadline=trade.clock+1050.
	var pictures={}
	var paused=false
	var seen={}
	while trade.clock<deadline and seen.size()<drops.size():
		await sim.get_tree().process_frame
		var active={}
		for job in trade.jobs:
			if not job.has("shop"):continue
			var s=job.shop
			if active.has(s.key) or s.pending!=s.batch:
				errors.append("duplicate or unreserved shipment")
				break
			active[s.key]=true
			if job.step==4 and job.age==0. and not paused:
				var at=job.cargo[0].global_position
				var value=s[s.bin]
				sim.rate=3
				for i in 5:await sim.get_tree().process_frame
				if at!=job.cargo[0].global_position or s[s.bin]!=value:errors.append("pause")
				sim.rate=2
				paused=true
			if job.step==4 and not pictures.has(s.key):
				var d=drops[s.key]
				var left=2.*d.distance/PACE+1.-job.age
				if job.age>d.distance/PACE+1. and left<2.9:
					pictures[s.key]=true
					await look_at_stop(job,s,"delivery-"+s.key)
		for key in drops:
			var s=shop[key]
			if s.receipts:seen[key]=s.receipts
			# Debits are consumption by workshop batches or by paying customers.
			var balance=initial[key]+s.receipts*s.batch-(s.made if s.bin=="inputs" else s.sales)
			if s[s.bin]!=balance:errors.append([key,"inventory",balance,s[s.bin]])
		for bay in [2,3]:
			var staged=goods.stock[bay]
			for i in staged.size():
				for j in i:
					if staged[i].position.distance_to(staged[j].position)<.5:errors.append("overlapping intake")
		if errors.size()>10:break
	sim.rate=3
	var loaded={}
	for row in logbook:
		if row[0]=="pickup":
			if loaded.has(row[1]):errors.append("duplicate order")
			loaded[row[1]]=row[2]
		else:
			var s=shop[row[1]]
			if loaded.get(s.key)!=row[2] or row[4]-row[3]!=s.batch:errors.append(row)
			if not Geometry2D.is_point_in_polygon(town.v2(row[5]),town.building_polys[s.lot]):errors.append(["outside",s.key])
			loaded.erase(s.key)
	for i in 2:
		var s=store(i)
		if s.stock<0 or s.stock!=6+s.receipts-s.sales-s.sent:errors.append(["depot",s.key])
	if seen.size()!=drops.size() or not paused:errors.append("incomplete run")
	print("Outbound ledger ",logbook)
	print("Delivery time ",trade.clock," served ",seen," captures ",pictures," errors ",errors)
	sim.get_tree().quit(0 if errors.is_empty() else 1)

