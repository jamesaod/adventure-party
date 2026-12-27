extends Node3D
## Stormbloom's repeating local day. Keep schedules independent of model visibility.
const Home=preload("res://storm_routines.gd")
const Cast=preload("res://storm_cast.gd")
const RATES=[1,6,30,0]
const LIMIT=112
# Beyond the nearest houses favour street traffic within the shared actor pool.
const NEAR_INTERIOR=16.
const INTERIOR_RANGE=36.
var night=preload("res://storm_night.gd").new()
var home_lights=preload("res://storm_lighting.gd").new()
var families=preload("res://storm_family.gd").new()
var inspector=preload("res://storm_inspector.gd").new()
const Motion=preload("res://storm_motion.gd")
var last_walker=-1
var seen_styles={}
var street_ready=false
var browse_walkers=false
var crowd=preload("res://storm_crowd.gd").new()
var fleet=preload("res://storm_fleet.gd").new()
var business=preload("res://storm_business.gd").new()
var trade=preload("res://storm_trade.gd").new()
var freight=preload("res://storm_freight.gd").new()
var street=preload("res://storm_street.gd").new()
var social=preload("res://storm_social.gd").new()
var town
var cast
var world
var people
var points=[]
var routes=[]
var distances=[]
var room={}
var doors={}
var inside_nodes={}
var facing={}
var dock_lines=[]
var automatic={}
var stock=[]
var active=[]
var actors={}
var pool=[]
var pavement
var cobble
var sun
var time=600.
var rate=0
var tick=0.
var nearby=""
var moving=0
var lights=[]
var rng=RandomNumberGenerator.new()
func setup(city):
	town=city
	var then=Time.get_ticks_msec()
	rng.seed=14963
	cast=Cast.new()
	world=JSON.parse_string(FileAccess.get_file_as_string("res://storm_walk.json"))
	var book=JSON.parse_string(FileAccess.get_file_as_string("res://storm_day.json"))
	people=book.cast
	for a in world.points:points.append(Vector2(a[0],a[1]))
	pavement=Marshalls.base64_to_raw(world.paving)
	cobble=Marshalls.base64_to_raw(world.road)
	for i in world.rooms.size():
		for p in world.rooms[i]:
			room[int(p)]=i
			inside_nodes[int(p)]=true
		var e=world.entries[i]
		assert(town.v2(town.entrances[i].origin).distance_to(Vector2(e[1],e[2]))<.01)
		doors[Vector2(e[1],e[2]).snapped(Vector2.ONE*.001)]=i
	for edge in world.edges:
		var a=int(edge[0])
		var b=int(edge[1])
		if room.has(a):inside_nodes[b]=true
		if room.has(b):inside_nodes[a]=true
	for pair in world.meetings:
		facing[int(pair[0])]=Vector2.RIGHT
		facing[int(pair[1])]=Vector2.LEFT
	for v in town.quay:
		if v.z>=-80. and v.z<=82. and v.x<40.:fleet.wharf.append(v)
	add_child(business)
	business.register(self,book)
	fleet.fishing_routes(self,book)
	for list in book.routes:
		var path=PackedInt32Array(list)
		var d=PackedFloat32Array([0.])
		for j in range(1,path.size()):d.append(d[-1]+points[path[j-1]].distance_to(points[path[j]]))
		distances.append(d)
		routes.append(path)
	for i in people.size():identity(i,people[i])
	families.build(people,town.home_book.jobs)
	Home.prepare(town.home_book.jobs,people)
	for p in people:p.motion=Motion.new(p)
	social.prepare(self)
	add_child(night)
	night.setup(town,cast,people)
	add_child(freight)
	freight.setup(self)
	add_child(home_lights)
	home_lights.setup(town)
	for item in town.get_children():
		if item is DirectionalLight3D:sun=item
	for dock in world.docks:
		var a=points[int(dock[0])]
		var b=points[int(dock[-1])]
		var axis=(b-a).normalized()
		dock_lines.append([a-axis*3.4,b+axis*1.65])
		for j in dock.size():facing[int(dock[j])]=axis.orthogonal()*(1 if j%2 else -1)
	add_child(fleet)
	fleet.setup(self)
	for i in world.stalls.size():counter(i,world.stalls[i])
	for j in 16:
		var lamp=OmniLight3D.new()
		lamp.light_color=Color("ffb469")
		lamp.omni_range=3.85
		add_child(lamp)
		lights.append(lamp)
	add_child(trade)
	trade.setup(self)
	business.furnish()
	add_child(inspector)
	inspector.setup(self)
	refresh()
	print("Stormbloom day ",people.size()," residents, ",routes.size()," routes, ",Time.get_ticks_msec()-then," ms")
	if "--people-check" in OS.get_cmdline_user_args():check()
func pick(list):return list[rng.randi_range(0,list.size()-1)]
func identity(i,p):
	var female=rng.randf()<.51
	var given=pick(["Anja","Edda","Hilde","Liv","Signe","Freya","Asta","Inga","Runa","Kari","Bodil","Dagny","Alva","Elin","Una","Tora","Ida","Maren","Brynja","Astrid"] if female else ["Otto","Arne","Jens","Einar","Harald","Lars","Bjorn","Olaf","Nils","Sven","Gunnar","Tomas","Rolf","Mikkel","Anders","Leif","Torsten","Ivar","Andor","Knut"])
	p.title=given+" "+["Holm","Kall","Falk","Dahl","Strand","Vik","Berg","Dale","Skov","Lind","Holt","Voss","Ravn","Sund","Lund","Havn","Birk","Krog","Sten"][int(p.home)%19]
	var watch=p.job.begins_with("Watch")
	var cut="Peasant"
	if watch:cut="Leader" if p.job=="Watch captain" else "Warrior"
	var suit=cut+("_Female_" if female else "_Male_")+("01" if cut=="Leader" else pick(["01","02"]))
	var hair="Hair_0"+str(pick([1,2,3,4,5]) if female else pick([6,7,8,9]))
	p.hair=hair
	if watch:hair=pick(["Helmet_01","Helmet_03"])
	var beard="" if female or rng.randf()<.32 else "Beard_0"+str(rng.randi_range(1,5))
	p.look=[suit,hair,beard]
	p.height=rng.randf_range(.91,1.045)
	p.dye=4 if watch else rng.randi_range(0,14)
	p.greetings={}
	p.greeting=null
	p.street_step=1.
	p.street_look=0.
	p.id=i
	p.idx=-1
	p.phase=rng.randf()*TAU
	p.target=Vector2.ZERO
	p.dir=Vector2.from_angle(p.phase)
	p.gait=0.
	p.door=-1
	p.travel=false
func counter(i,s):
	var base=Node3D.new()
	add_child(base)
	base.position=Vector3(s[0],.104,s[1])
	var sign_x=s[2]
	facing[int(s[3])]=Vector2.RIGHT*sign_x
	for k in [4,5]:facing[int(s[k])]=Vector2(-sign_x,.41 if k==4 else -.41).normalized()
	cast.prop(base,"Table",Vector3.ZERO,.84)
	var barrier=StaticBody3D.new()
	base.add_child(barrier)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(1.28,1.36,2.55)
	shape.position.y=.39
	barrier.add_child(shape)
	var goods=Node3D.new()
	base.add_child(goods)
	stock.append(goods)
	var kind=["Apple","Cabbage","Flatbread","Fish_Pile","Cabbage","Flatbread"][i]
	cast.prop(goods,"Basket",Vector3(0,.68,-.84),.88)
	var count=2 if i==3 else 4
	for j in count:
		for k in (1 if i==3 else 3):
			var pt=Vector3((k-(0 if i==3 else 1))*.37,.68,-.26+j*.38*4./count)
			cast.prop(goods,kind,pt,.89,rng.randf_range(-.3,.3))
			if i in [0,2,5]:cast.prop(goods,kind,pt+Vector3(.03,.108,0),.84,.42)
func _input(e):
	if inspector.typing():return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_6:view_chat()
		if e.keycode==KEY_7:browse_walkers=true
		if e.keycode==KEY_8:street.preview=true
		if e.keycode==KEY_9:freight.browse=true
		if e.keycode==KEY_K:business.browse=-1 if e.shift_pressed else 1
		if e.keycode==KEY_B:trade.browse=true
		if e.keycode==KEY_0:fleet.browse=true
		if e.keycode==KEY_T:rate=(rate+1)%RATES.size()
		if e.keycode==KEY_N:
			for mark in [340,360,480,600,750,960,1026,1112,1116,1195,1272,1320,1380,1780]:
				if mark>time+1.:
					seek(fmod(mark,1440.))
					break
func _physics_process(_dt):
	if not street_ready:
		street_ready=true
		street.prepare(self)
		trade.delivery.plan()
		refresh()
	if business.browse:
		business.visit(business.browse)
		business.browse=0
	if trade.browse:
		trade.browse=false
		trade.visit(self)
	if fleet.browse:
		fleet.browse=false
		fleet.visit(self)
	if freight.browse:
		freight.browse=false
		freight.visit(self)
	if street.preview:
		street.preview=false
		street.visit(self)
	if browse_walkers:
		browse_walkers=false
		Motion.browse(self)

func view_chat():
	# Visit an active conversation, otherwise the next scheduled meeting.
	var best=INF
	var target=null
	for session in social.sessions:
		if session.meal:continue
		var wait=0. if time*6.>=session.start and time*6.<session.end else fposmod(session.start-time*6.,8640.)
		if wait<best:
			best=wait
			target=session
	if target==null:return
	var resident=people[target.first]
	for key in resident.exchanges:
		if not target in resident.exchanges[key]:continue
		var left=points[routes[int(resident.day[key][1])][-1]]
		town.start_view(0)
		town.player.position=Vector3(left.x+.76,.91,left.y+2.17)
		town.yaw=0.
		town.pitch=-.245
		night.reset_sound()
		refresh()
		break

func seek(value):
	night.reset_sound()
	time=value
	for p in people:p.idx=-1
	refresh()
	for body in actors.values():body.set_meta("reset",true)
func status():
	return "\n%02d:%02d   %d residents     T  %s    N  Next period    I  Inspect    6  Conversation    7  Walkers    8  Greetings    9  Carts    0  Harbor    B  Trade    K  Businesses    %s"%[int(time/60),int(time)%60,people.size(),"Paused" if RATES[rate]==0 else str(RATES[rate])+"×",nearby]+trade.status()+business.status()
func light():
	var daylight=smoothstep(295.,440.,time)*(1.-smoothstep(1050.,1220.,time))
	home_lights.begin(daylight,time)
	town.materials[town.WATER].set_shader_parameter("sunlight",daylight)
	var env=town.cam.environment
	var sky=env.sky.sky_material
	sun.light_energy=lerpf(.11,1.23,daylight)
	sun.light_color=Color("91b8fa").lerp(Color("ffe0b1"),daylight)
	env.ambient_light_energy=lerpf(.21,.51,daylight)
	env.ambient_light_color=Color("7294d2").lerp(Color("c3d3ef"),daylight)
	env.fog_light_color=Color("24304b").lerp(Color("d2c8ae"),daylight)
	sky.sky_top_color=Color("090e20").lerp(Color("386da8"),daylight)
	sky.sky_horizon_color=Color("233250").lerp(Color("fff0d6"),daylight)
	sky.ground_horizon_color=Color("233250").lerp(Color("decdaa"),daylight)
	sky.ground_bottom_color=Color("101827").lerp(Color("8e7866"),daylight)
	for goods in stock:goods.visible=time>=410 and time<1075
	var sites=[]
	if daylight<.999 and not town.overhead:
		for frame in town.entrances:
			var d=frame.origin.distance_squared_to(town.player.position)
			if d<36.*36.:sites.append([d,frame*Vector3(0,2.72,.68)])
		sites.sort_custom(func(a,b):return a[0]<b[0])
	for j in lights.size():
		lights[j].visible=j<sites.size()
		if lights[j].visible:
			lights[j].position=sites[j][1]
			lights[j].light_energy=(1.-daylight)*2.7
func level(q):
	var b=world.bounds
	var x=floori((q.x-b[0])*4.)
	var z=floori((q.y-b[1])*4.)
	var k=x+z*int(b[2])
	if x>=0 and z>=0 and x<b[2] and z<b[3]:
		var flag=1<<(k%8)
		if pavement[k>>3]&flag:return .104
		if cobble[k>>3]&flag:return .036
	if q.x>6:
		for line in dock_lines:
			if Geometry2D.get_closest_point_to_segment(q,line[0],line[1]).distance_squared_to(q)<1.:return .11
	return -.038
func locate(p):
	var day=p.day
	if p.idx<0 or time<p.begin or time>=p.until:
		var idx=day.size()-1
		for j in day.size():
			if day[j][0]>time:break
			idx=j
		p.idx=idx
		p.begin=day[idx][0]-(1440. if day[idx][0]>time else 0.)
		p.until=day[idx+1][0] if idx+1<day.size() else (day[0][0] if p.begin<0 else day[0][0]+1440.)
		p.track=int(day[idx][1])
		p.act=day[idx][2]
		p.routine=p.routines.get(str(idx))
		p.stop=routes[p.track][-1]
		p.room=room.get(p.stop,-1)
		p.motion.route(p,distances[p.track][-1])
	var ids=routes[p.track]
	var distances_to=distances[p.track]
	p.motion.reset_step()
	var encounter=p.greetings.get(p.idx)
	var clock=time*6.
	p.greeting=encounter if encounter!=null and clock>=encounter.start and clock<encounter.end else null
	var walk=((time-p.begin)*6.-street.lost(encounter,clock))*p.motion.speed
	p.street_step=1.
	p.travel=walk<distances_to[-1]
	p.door=-1
	p.in_house=p.room>=0
	p.floor_y=.104
	p.stroll=false
	p.change=-1.
	p.bend=0.
	p.returning=false
	p.task=""
	p.rest=0.
	if p.travel:
		var j=clampi(distances_to.bsearch(walk),1,ids.size()-1)
		p.in_house=inside_nodes.has(ids[j-1]) or inside_nodes.has(ids[j])
		var a=points[ids[j-1]]
		var b=points[ids[j]]
		p.dir=a.direction_to(b)
		p.target=a+p.dir*(walk-distances_to[j-1])
		if encounter!=null:street.separate(p,encounter,clock)
		p.gait=p.motion.phase(walk,distances_to[-1],false)
		if j+1<ids.size() and distances_to[j]-walk<1.35:
			var next_dir=b.direction_to(points[ids[j+1]])
			p.motion.turn=-p.dir.angle_to(next_dir)*(1.-smoothstep(0.,1.35,distances_to[j]-walk))
		for q in [a,b]:
			if p.target.distance_squared_to(q)<2.72:
				var key=q.snapped(Vector2.ONE*.001)
				if doors.has(key):p.door=doors[key]
	else:
		p.target=points[p.stop]
		p.dir=facing.get(p.stop,Vector2.from_angle(p.phase))
		if p.routine!=null:Home.update(p,(time-p.begin)*6.)
	social.locate(p,clock)
	if p.greeting!=null:
		p.exchange=p.greeting
		street.stance(p,clock)
func refresh():
	light()
	active.clear()
	moving=0
	var candidates=[]
	var here=town.v2(town.focus if town.overhead else town.player.position)
	var radius=clampf(town.span*.8,65.,240.) if town.overhead else 77.
	for p in people:
		locate(p)
		home_lights.resident(p,room,routes)
		if p.travel or p.stroll:moving+=1
		var d=p.target.distance_squared_to(here)
		if d>=radius*radius:continue
		# Keep nearby interiors populated across windows and thresholds. The
		# depth buffer handles walls and closed doors, including during a swing.
		if not p.travel and p.room>=0:
			if town.overhead:continue
			if p.room!=town.room_id:
				if d>=INTERIOR_RANGE*INTERIOR_RANGE:continue
				d+=maxf(0.,d-NEAR_INTERIOR*NEAR_INTERIOR)*4.
				if p.floor_y>2.:d*=2.
		candidates.append([d,p.id])
	business.update(0.)
	home_lights.arrange()
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	var keep={}
	for i in mini(candidates.size(),LIMIT):
		var id=candidates[i][1]
		keep[id]=true
		active.append(people[id])
	for id in actors.keys():
		if keep.has(id):continue
		var body=actors[id]
		body.visible=false
		pool.append(body)
		actors.erase(id)
	for p in active:
		if actors.has(p.id):continue
		var actor=pool.pop_back() if pool else cast.actor(self)
		actors[p.id]=actor
		cast.dress(actor,p)
		actor.set_meta("reset",true)
	crowd.gather(self)
func traffic(dt):
	var need={}
	for job in trade.jobs:
		if job.step==4 and job.age>0.:need[job.shop.lot]=true
	for p in active:
		locate(p)
		if p.door>=0:need[p.door]=true
	for id in need:
		if automatic.has(id):automatic[id]=1.1
		if town.door_motion.has(id):
			if town.door_motion[id].y==0.:
				town.door_motion[id]=Vector2(town.door_motion[id].x,1.)
				automatic[id]=1.1
		elif not town.leaves[id].has_meta("opened"):
			town.door_motion[id]=Vector2(0.,1.)
			automatic[id]=1.1
	for id in automatic.keys():
		automatic[id]-=dt
		if automatic[id]>0. or town.door_motion.has(id):continue
		if town.leaves[id].has_meta("opened"):
			if town.v2(town.player.position-town.entrances[id].origin).length()<1.85:continue
			town.door_motion[id]=Vector2(1.,0.)
		automatic.erase(id)
func _process(dt):
	if town==null:return
	if time+dt*RATES[rate]/6.>=1440.:business.next_day()
	time=fmod(time+dt*RATES[rate]/6.,1440.)
	tick-=dt
	if tick<=0.:
		tick=.23
		refresh()
	traffic(dt)
	var viewer=town.v2(town.player.position)
	var closest=4.*4.
	night.begin_frame(town.overhead or rate!=0)
	var seconds=dt*RATES[rate]
	trade.sail(seconds)
	fleet.advance(seconds)
	freight.advance(self,dt)
	trade.transfer(seconds)
	business.update(seconds/6.)
	var positions=crowd.solve(self,dt)
	nearby=""
	var clock=time*6.
	home_lights.flicker(clock)
	for p in active:
		var body=actors[p.id]
		var pt=positions[p.id]
		var indoors=not p.travel and p.room>=0
		var d=viewer.distance_squared_to(pt)
		if d<closest and not town.overhead and absf(town.player.position.y-.81-p.floor_y)<1.55 and (town.room_id>=0)==p.in_house and (not indoors or town.room_id==p.room):
			closest=d
			nearby=p.title+"   ·   "+p.job+"   ·   "+Home.label(p)
		var y=p.floor_y if p.in_house or p.door>=0 else level(pt)
		var angle=home_lights.face_lamp(p,atan2(p.dir.x,p.dir.y))
		var reset=body.get_meta("reset")
		var blend=1. if reset else 1.-exp(-dt*14.)
		body.position=Vector3(pt.x,lerpf(body.position.y,y,blend),pt.y)
		night.update_person(p,body,clock,y)
		body.rotation.y=lerp_angle(body.rotation.y,angle,blend)
		body.set_meta("reset",false)
		if d<625. or reset or (Engine.get_process_frames()+p.id)%4==0:
			var item=business.tool(p)
			if p.act=="Fishing" and not p.travel:item="Rod"
			if p.act=="Unloading" and not p.travel:item="Sack"
			if p.act=="Patrolling" and (time>1130 or time<375):item="Lamp"
			if p.act=="Buying" or (p.travel and p.day[p.idx-1][2]=="Buying"):item="Basket"
			if p.task=="eat" and p.rest>.94 and home_lights.tending.find_key(p.id)==null:item="Bread"
			if p.hair!=p.look[1]:
				var hat=cast.meshes[p.hair if (p.task!="" and (p.task!="sleep" or p.change>=1.46)) else p.look[1]]
				if body.get_child(1).mesh!=hat:body.get_child(1).mesh=hat
			cast.gear(body,item)
			var cues=null
			if p.greeting!=null:cues=street.sample(p,clock)
			elif p.exchange!=null:cues=social.sample(p,clock)
			cast.pose(body,p.gait,p.street_step if p.travel or p.stroll else 0.,clock+p.phase,p.act,p.task,p.rest,p.bend,cues,p.motion)
			business.work_pose(p,body,clock)
			home_lights.reach(p,body,cast)
	night.finish_frame()
func check_lighting():
	var old=rate
	rate=3
	town.start_view(3)
	var frame=town.entrances[7]
	var person=people[29]
	var bed=person.routines["6"]
	var settle=1272.+(bed[1]+bed[6][-1]/person.speed)/6.
	for stage in [["day",600.],["strike",home_lights.lighting_time(7)+.026],["dusk",1118.],["window",1118.],["late",1220.],["lamp",settle+.419],["dark",settle+.54],["night",1370.],["dawn",340.]]:
		var eye=Vector3(-29.34,.91,-8.24)
		var aim=Vector3(-27.32,1.14,-8.51)
		town.room_id=7
		if stage[0]=="window":
			town.room_id=-1
			eye=frame*Vector3(3.44,.91,1.25)
			aim=frame*Vector3(1.34,1.37,-3.60)
		if stage[0] in ["lamp","dark"]:
			eye=Vector3(-19.33,4.09,-3.84)
			aim=Vector3(-20.34,4.34,-1.81)
		town.player.position=eye
		var dir=aim-eye-Vector3.UP*.76
		town.yaw=atan2(-dir.x,-dir.z)
		town.pitch=asin(dir.normalized().y)
		seek(stage[1])
		await town.shot("lights-"+stage[0])
		var found=[]
		for site in home_lights.nearby:
			if site[4]==7:found.append(site[1])
		print("Lighting ",stage[0]," house 7 ",found)
		if stage[0] in ["night","day","dark"]:assert(found.is_empty())
		if stage[0] in ["dusk","window","late","dawn"]:assert("candle" in found)
		if stage[0]=="lamp":assert(found==["lamp"])
		if stage[0]=="strike":print("At the wick ",home_lights.tending.find_key(29))
	town.start_view(0)
	rate=old
	seek(600.)

func check_home():
	var old=rate
	rate=3
	town.start_view(3)
	var person=people[29]
	var bed=person.routines["6"]
	var up=bed[5][2].distance_to(bed[5][3])*.5
	for j in [1,2]:up+=bed[5][j-1].distance_to(bed[5][j])
	for stage in [
		["supper",1116.,Vector3(-29.34,.91,-8.24),Vector3(-27.32,1.14,-8.51)],
		["bite",1116.+fposmod(PI*.5-(1116.*6.+person.phase)*1.61,TAU)/(6.*1.61),Vector3(-25.86,.91,-7.19),Vector3(-27.38,1.14,-8.40)],
		["desk",399.,Vector3(-21.,4.09,-6.64),Vector3(-19.17,4.34,-7.86)],
		["steps",1272.+(bed[1]+up/person.speed)/6.,Vector3(-19.95,.91,-8.32),Vector3(-22.74,2.69,-9.53)],
		["change",1272.+(bed[1]+bed[6][-1]/person.speed+2.53)/6.,Vector3(-19.33,4.09,-3.84),Vector3(-20.34,4.18,-1.81)],
		["asleep",1370.,Vector3(-20.46,4.09,-4.67),Vector3(-21.41,4.08,-2.26)],
		["midnight",.01,Vector3(-19.50,4.09,-2.87),Vector3(-21.41,4.08,-2.26)],
		["up",1272.+(bed[2]-up/person.speed)/6.-1440.,Vector3(-19.95,.91,-8.32),Vector3(-22.74,2.69,-9.53)],
		["family",1026.,Vector3(-29.34,.91,-8.24),Vector3(-27.32,1.14,-8.51)],
		["breakfast",340.,Vector3(-29.34,.91,-8.24),Vector3(-27.32,1.14,-8.51)]
	]:
		town.player.position=stage[2]
		town.room_id=7
		var aim=stage[3]-stage[2]-Vector3.UP*.76
		town.yaw=atan2(-aim.x,-aim.z)
		town.pitch=asin(aim.normalized().y)
		seek(stage[1])
		await town.shot("home-"+stage[0])
		assert(actors.has(29))
		if stage[0] in ["steps","up"]:assert(person.stroll and person.floor_y>1.5 and person.floor_y<2.)
		if stage[0] in ["asleep","midnight"]:assert(person.rest==1. and person.task=="sleep" and person.floor_y>3.)
		if stage[0] in ["supper","breakfast"]:assert(person.task=="eat" and person.rest==1.)
		if stage[0]=="family":assert(people[48].task=="eat" and people[612].task=="eat" and people[48].target.distance_to(people[612].target)>1.)
		print("Home ",stage[0]," ",person.task," ",person.rest," ",person.floor_y," actor ",actors.has(29))
	town.start_view(0)
	rate=old
	seek(600.)
func check_windows():
	# House 7 has three awake occupants at 10:00 and a window on either side.
	var frame=town.entrances[7]
	var previous_rate=rate
	rate=3
	town.start_view(3)
	town.turn_door(7,false)
	seek(600.46)
	var occupants={}
	for p in people:
		if p.travel or p.room!=7 or p.act=="Sleeping":continue
		assert(actors.has(p.id))
		occupants[p.id]=actors[p.id]
	assert(not occupants.is_empty())
	for stage in ["window","closed","open","inside"]:
		if stage=="open":town.turn_door(7,true)
		var eye=Vector3(-.52,.91,1.42)
		if stage=="window":eye=Vector3(3.44,.91,1.25)
		if stage=="inside":eye=Vector3(0,.91,-.62)
		town.player.position=frame*eye
		var aim=frame*Vector3(1.34,1.37,-3.60)-town.player.position-Vector3.UP*.76
		town.yaw=atan2(-aim.x,-aim.z)
		town.pitch=asin(aim.normalized().y)
		await get_tree().physics_frame
		await get_tree().physics_frame
		refresh()
		await town.shot("residents-"+stage)
		assert(town.room_id==(7 if stage=="inside" else -1))
		for id in occupants:
			assert(actors.get(id)==occupants[id] and occupants[id].is_visible_in_tree())
		print("House 7 ",stage," room ",town.room_id," retained ",occupants.size())
	town.turn_door(7,false)
	town.start_view(0)
	rate=previous_rate
	seek(600.)
func check_night():
	var old=rate
	town.start_view(3)
	town.room_id=7
	town.player.position=Vector3(-19.50,4.09,-2.87)
	var aim=Vector3(-21.41,4.085,-2.26)-town.player.position-Vector3.UP*.76
	town.yaw=atan2(-aim.x,-aim.z)
	town.pitch=asin(aim.normalized().y)
	var person=people[47]
	var settle=0.
	var wake=0.
	for key in person.routines:
		var bed=person.routines[key]
		if bed[0]=="sleep":
			settle=person.day[int(key)][0]+(bed[1]+bed[6][-1]/person.speed)/6.
			wake=fposmod(person.day[int(key)][0]+(bed[2]-bed[6][-1]/person.speed+.5)/6.,1440.)
	print("Testing bedtime ",person.job," home ",person.home," at ",settle)
	rate=0
	seek(settle-.25)
	var peak=-200.
	night.played.clear()
	while time<settle+1.69:
		await get_tree().process_frame
		peak=max(peak,AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0))
	print("Bedroom cues ",night.played," peak ",peak," dB")
	for kind in ["step","boots","mail","creak","linen","breath"]:assert(night.played.has(kind))
	await town.shot("home-single")
	assert(actors[person.id].get_child(1).mesh==cast.meshes[person.hair])
	assert(actors[person.id].get_child(0).mesh==cast.meshes["Tucked_"+person.look[0]])
	rate=3
	await get_tree().process_frame
	await get_tree().process_frame
	assert(night.last.is_empty())
	seek(wake)
	await town.shot("home-dressed")
	assert(actors[person.id].get_child(0).mesh==cast.meshes[person.look[0]])
	assert(actors[person.id].get_child(1).mesh==cast.meshes[person.look[1]])
	assert(night.occupied.get(person.bed_frame.origin,Vector2i(-1,-1))[person.side]==-1)
	print("Watch clothing and helmet restored, boots cleared")
	town.start_view(0)
	rate=old
	seek(600.)
func check():
	families.verify(self)
	await Motion.verify(self)
	await street.verify(self)
	await crowd.verify(self)
	await social.verify(self)
	var floors=FileAccess.open(OS.get_environment("AP_CAPTURE")+"/.local/storm-levels.json",FileAccess.WRITE)
	floors.store_string(JSON.stringify(town.levels))
	floors.close()
	town.hud.hide()
	await inspector.verify()
	await check_windows()
	await check_lighting()
	await check_home()
	await check_night()
	await night.verify(self)
	for i in 12:await get_tree().process_frame
	print("Market active ",active.size()," walking city ",moving)
	await town.shot("pop-market")
	town.player.position=Vector3(-7.2,.91,3.7)
	town.yaw=.81
	town.pitch=-.09
	await town.shot("pop-seller")
	town.player.position=Vector3(-1,.91,8)
	town.yaw=.96
	town.pitch=-.082
	await town.shot("pop-friends")
	town.start_view(2)
	seek(530.)
	await town.shot("pop-pier")
	town.start_view(0)
	for t in [390.,600.,742.,1050.,1140.,1330.,1439.99,0.]:
		seek(t)
		print("Time ",t," nearby ",active.size()," walking ",moving)
		if t==1330.:
			town.yaw=-.65
			await town.shot("pop-watch")
		if t==600.:
			town.player.position=Vector3(-4,.91,9.5)
			town.yaw=.49
			await town.shot("pop-street")
			town.start_view(0)
	town.start_view(3)
	var selected
	for p in people:
		if p.home!=7:continue
		for event in p.day:
			var path=routes[int(event[1])]
			if path.size()>3 and path[0]==p.bed:
				selected=p
				seek(event[0]+.003)
				break
		if selected!=null:break
	if selected!=null:
		var saw_open=false
		var moved=false
		var first=selected.target
		for j in 250:
			time+=.012
			await get_tree().physics_frame
			if town.leaves[7].has_meta("opened"):saw_open=true
			if selected.target.distance_to(first)>2.:moved=true
		print("Door state ",automatic.get(7),town.door_motion.get(7)," FPS ",Engine.get_frames_per_second())
		print("Threshold test ",saw_open," moved ",moved," closed ",not town.leaves[7].has_meta("opened"))
	town.start_view(0)
	seek(600.)
	for j in 70:await get_tree().physics_frame
	print("Market FPS ",Engine.get_frames_per_second(),"  nearby ",active.size(),"  pooled ",pool.size())
	town.hud.show()
	await town.shot("pop-hud")
	set_process(false)
	for j in town.entrances.size():town.turn_door(j,true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var tested={}
	var blocked=[]
	for path in routes:
		for j in range(1,path.size()):
			var key=Vector2i(mini(path[j-1],path[j]),maxi(path[j-1],path[j]))
			if tested.has(key):continue
			tested[key]=true
			var a=points[key.x]
			var b=points[key.y]
			var start=Transform3D(Basis.IDENTITY,Vector3(a.x,.91,a.y))
			var motion=Vector3(b.x-a.x,0.,b.y-a.y)
			if town.player.test_move(start,motion) or town.player.test_move(start.translated(motion),-motion):
				blocked.append([key.x,key.y,a.x,a.y,b.x,b.y])
	print("Pedestrian path segments ",tested.size()," blocked ",blocked.size())
	var report=FileAccess.open(OS.get_environment("AP_CAPTURE")+"/.local/blocked-walk.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(blocked))
	for j in town.entrances.size():town.turn_door(j,false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# The resident is narrower than the first-person player capsule.
	var shape=town.player.get_child(0).shape
	var old_radius=shape.radius
	shape.radius=.248
	var checked={}
	var hits=[]
	for p in people:
		for job in p.routines.values():
			var path=job[5]
			for j in range(1,path.size()):
				var a=path[j-1]+Vector3.UP*.806
				var b=path[j]+Vector3.UP*.806
				var key=[a,b]
				if checked.has(key):continue
				checked[key]=true
				if town.player.test_move(Transform3D(Basis.IDENTITY,a),b-a) or town.player.test_move(Transform3D(Basis.IDENTITY,b),a-b):
					hits.append([p.id,a,b])
	shape.radius=old_radius
	print("Indoor segments ",checked.size()," blocked ",hits.size()," ",hits.slice(0,3))
	get_tree().quit()
