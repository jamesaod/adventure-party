extends Node3D
## One-way freight circuit along the west road, north road and market aisle.
const Team=preload("res://storm_team.gd")
var teams=[]
var route=PackedVector2Array()
var cumulative=PackedFloat32Array()
var length_m=0.
var selected=-1
var browse=false
var yielded={}
var testing="--cart-check" in OS.get_cmdline_user_args()
var close_passes=0
var clearance=INF
var hooves=0

func setup(sim):
	var file=FileAccess.open("res://storm_cart.bin",FileAccess.READ)
	file.seek_end(-4)
	var size=file.get_32()
	file.seek_end(-4-size)
	sim.cast.load_parts(file,JSON.parse_string(file.get_buffer(size).get_string_from_utf8()))
	var paths=sim.town.paths
	var turns=[]
	for i in 4:turns.append(sim.town.v2(paths[0][i]))
	for i in [2,1,0]:turns.append(sim.town.v2(paths[4][i]))
	# The narrow paved connector cuts across two stalls. Use the clear aisle.
	turns.append_array([Vector2(-.44,-15),Vector2(-.44,5),Vector2(-.44,16.6),Vector2(-17,12)])
	for i in turns.size():
		var p=turns[i]
		var cut=[2.,3.,4.,3.1,3.3,3.,3.,3.,3.,4.2,1.][i]
		var a=p.move_toward(turns[i-1],cut)
		var b=p.move_toward(turns[(i+1)%turns.size()],cut)
		for j in 13:
			var t=j/12.
			var point=a.lerp(p,t).lerp(p.lerp(b,t),t)
			if not route.is_empty():length_m+=route[-1].distance_to(point)
			route.append(point)
			cumulative.append(length_m)
	length_m+=route[-1].distance_to(route[0])
	cumulative.append(length_m)
	route.append(route[0])
	for i in 3:
		var team=Team.new()
		add_child(team)
		team.setup(sim,i)
		teams.append(team)
		team.travel=cumulative[8*13]-8.+i*length_m/3.
		place(team)
		team.animate(sim,0.,0.)
	if testing:verify.call_deferred(sim)

func point_at(distance):
	var d=fposmod(distance,length_m)
	var i=clampi(cumulative.bsearch(d),1,route.size()-1)
	return route[i-1].lerp(route[i],inverse_lerp(cumulative[i-1],cumulative[i],d))

func place(team):
	var d=team.travel
	team.base=point_at(d)
	team.forward=point_at(d-.55).direction_to(point_at(d+.55))
	var axle=d-2.93
	team.rear=point_at(axle)
	var heading=point_at(axle-.88).direction_to(point_at(axle+.88))
	team.horse.position=Vector3(team.base.x,maxf(.036,get_parent().level(team.base)),team.base.y)
	team.horse.rotation.y=atan2(team.forward.x,team.forward.y)
	team.load_bed.position=Vector3(team.rear.x,maxf(.036,get_parent().level(team.rear)),team.rear.y)
	team.load_bed.rotation.y=atan2(heading.x,heading.y)

func advance(sim,dt):
	var viewer=sim.town.v2(sim.town.player.position)
	var seconds=dt*sim.RATES[sim.rate]
	for team in teams:
		var desired=1.48
		var dist=fposmod(teams[(team.number+1)%teams.size()].travel-team.travel,length_m)
		desired*=smoothstep(6.5,10.,dist)
		if not sim.town.overhead and sim.town.room_id<0:
			desired=minf(desired,safe_speed(team,viewer))
		for p in sim.active:
			if p.in_house or p.target.distance_squared_to(team.base)>32.:continue
			var body=sim.actors[p.id]
			var pt=p.target if body.get_meta("reset") else sim.town.v2(body.position)
			desired=minf(desired,safe_speed(team,pt))
		team.speed=move_toward(team.speed,desired,seconds*(3.8 if desired<team.speed else 1.2))
		if team.speed<.055 and desired<.055:team.speed=0.
		# Clamp to the stop line even at 30x, without bypassing obstacle braking.
		var stop=sim.trade.distance_left(team)
		team.speed=minf(team.speed,sqrt(4.2*stop))
		var moved=minf(stop,seconds*team.speed)
		if moved==stop:team.speed=0.
		team.travel=fposmod(team.travel+moved,length_m)
		place(team)
		team.animate(sim,moved,dt)

func safe_speed(team,point):
	var delta=point-team.base
	var along=team.forward.dot(delta)
	if along<0. or along>5. or absf(team.forward.cross(delta))>1.12:return 1.48
	return 1.48*clampf((along-2.04)/1.13,0.,1.)

# Use the same wall sweep as pedestrian avoidance. Choose a side before the
# horse arrives, and keep it until the rear wheels have cleared the walker.
func make_way(crowd,w,p,blend):
	if w.fixed or p.in_house or p.door>=0:return
	for team in teams:
		if team.base.distance_squared_to(w.base)>64.:continue
		var along=team.forward.dot(w.base-team.base)
		if along>7. or along< -5.8:continue
		var s=team.travel+along
		if along<0.:s=team.travel-2.93+(w.base-team.rear).dot(Vector2(team.load_bed.basis.z.x,team.load_bed.basis.z.z))
		var center=point_at(s)
		var normal=point_at(s-.35).direction_to(point_at(s+.35)).orthogonal()
		var lateral=(w.base-center).dot(normal)
		var factor=smoothstep(-5.8,-4.3,s-team.travel)*(1.-smoothstep(3.2,7.,s-team.travel))
		if absf(lateral)>1.55 or factor<=0.:continue
		var prior=(w.prev-center).dot(normal)
		var side=signf(prior if not w.reset and absf(prior)>.42 else lateral)
		if side==0.:side=1. if w.id%2 else -1.
		var goal=w.base+normal*(1.44*side-lateral)*factor
		var target=crowd.constrain_offset(w,goal)
		w.pos=target if w.reset else w.prev.lerp(target,blend)
		if testing and factor>.65 and target.distance_to(w.base)>.34:yielded[w.id]=true
		return

func protect(crowd,w,p):
	if w.fixed or p.in_house:return
	for team in teams:
		if w.pos.distance_squared_to(team.base)>37.:continue
		var axle=Vector2(team.load_bed.basis.z.x,team.load_bed.basis.z.z)
		var near=Geometry2D.get_closest_point_to_segment(w.pos,team.rear-axle*.84,team.rear+axle*.84)
		var front=Geometry2D.get_closest_point_to_segment(w.pos,team.rear+axle*.84,team.base+team.forward*1.14)
		for pt in [near,front]:
			var gap=1.24 if pt==near else .86
			if pt.distance_squared_to(w.pos)>=gap*gap:continue
			var push=pt.direction_to(w.pos)
			if push==Vector2.ZERO:push=team.forward.orthogonal()
			w.pos=crowd.constrain_offset(w,pt+push*gap)

func visit(sim):
	selected=(selected+1)%teams.size()
	var team=teams[selected]
	var spot=point_at(team.travel+4.)
	var tangent=point_at(team.travel+3.).direction_to(point_at(team.travel+5.))
	for side in [1.,-1.]:
		var eye=spot+tangent.orthogonal()*side*1.53
		if not sim.street.clear(sim,spot,eye):continue
		sim.town.start_view(0)
		sim.town.player.position=Vector3(eye.x,.91,eye.y)
		var look=eye-team.base
		sim.town.yaw=atan2(look.x,look.y)
		sim.town.pitch=-.105
		return

func verify(sim):
	while not sim.street_ready:await get_tree().process_frame
	var town=sim.town
	var team=teams[0]
	var start=team.travel
	var blocked=[]
	# Sweep the full axle width, with the same collision shell as the walker.
	for i in ceili(length_m*4.):
		var d=i*.25
		var p=point_at(d)
		var right=point_at(d-.4).direction_to(point_at(d+.4)).orthogonal()
		if not sim.street.clear(sim,p-right*.71,p+right*.71):blocked.append(p)
	print("Cart loop ",length_m," blocked ",blocked.size()," ",blocked.slice(0,4))
	var sound=AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,sound)
	sound.set_recording_active(true)
	town.hud.hide()
	town.player.position=Vector3(-5.45,.91,1.1)
	town.yaw=-.73
	town.pitch=-.11
	await town.shot("freight")
	var moved=0.
	var worst_pair=INF
	var frames=0
	while moved<15. and frames<1750:
		await get_tree().process_frame
		frames+=1
		var before=moved
		moved=team.travel-start
		if before<3.7 and moved>=3.7:
			town.yaw=-1.19
			await town.shot("horse")
		if before<7. and moved>=7.:
			town.yaw=-1.81
			await town.shot("cart")
		for p in sim.active:
			if p.in_house:continue
			var loc=town.v2(sim.actors[p.id].position)
			if loc.distance_to(team.base)>6.:continue
			var gap=Geometry2D.get_closest_point_to_segment(loc,team.rear,team.base).distance_to(loc)
			clearance=minf(clearance,gap)
			close_passes+=1
			for q in sim.active:
				if p.id==q.id or q.in_house:continue
				worst_pair=minf(worst_pair,loc.distance_to(town.v2(sim.actors[q.id].position)))
	sound.set_recording_active(false)
	var recording=sound.get_recording()
	recording.save_to_wav(OS.get_environment("AP_CAPTURE")+"/.local/storm-cart.wav")
	print("Freight travelled ",moved," sampled ",close_passes," minimum centre clearance ",clearance," yielded ",yielded.size()," audible ",team.audible," rotating ",team.wheels[0].rotation.x)
	print("Hoof contacts ",hooves," minimum pedestrian gap ",worst_pair)
	assert(blocked.is_empty() and clearance>.85 and yielded.size()>0 and moved>=15. and hooves>20)
	visit(sim)
	await town.shot("cart-view")
	visit(sim)
	await town.shot("wagon")
	team.travel=8.
	place(team)
	var block_at=point_at(team.travel+4.)
	town.player.position=Vector3(block_at.x,.91,block_at.y)
	sim.refresh()
	await get_tree().create_timer(4.).timeout
	print("Player stop speed ",team.speed," clearance ",team.base.distance_to(block_at)," audio ",team.rolling.playing)
	assert(team.speed==0. and not team.rolling.playing and team.base.distance_to(block_at)>1.65)
	town.start_view(0)
	await get_tree().create_timer(1.8).timeout
	assert(team.speed>1.)
	sim.rate=3
	for i in 4:await get_tree().process_frame
	for t in teams:assert(not t.rolling.playing)
	# Let every team pass through all the turns with the city active.
	town.start_view(town.views.size()-1)
	town.focus=Vector3(-40.,0.,-23.)
	town.span=156.
	var starts=[]
	for t in teams:
		t.travel=8.+t.number*length_m/3.
		place(t)
		starts.append(t.odometer)
	sim.refresh()
	sim.rate=1
	var elapsed=0.
	var shortest=0.
	while elapsed<300. and shortest<length_m:
		await get_tree().process_frame
		elapsed+=get_process_delta_time()*sim.RATES[sim.rate]
		shortest=INF
		for t in teams:shortest=minf(shortest,t.odometer-starts[t.number])
	for t in teams:print("Circuit ",t.number," distance ",t.odometer-starts[t.number]," last position ",t.base," speed ",t.speed)
	assert(shortest>=length_m)
	print("Cart checks finished")
	get_tree().quit()


