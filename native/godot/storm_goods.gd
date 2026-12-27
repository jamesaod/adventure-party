extends Node3D
## Physical cargo and the shore crew share the city's existing POLYGON cast.
const Motion=preload("res://storm_motion.gd")
const U=Vector3.UP
var cast
var crane
var slings=[]
var cable
var hook
var crew=[]
var bays=[]
var sideways=[Vector3.RIGHT,Vector3.RIGHT]
var stock=[[],[],[],[]]
var materials={}
var received=[0,0,0,0]

func timber(parent,where,size,color):
	var part=MeshInstance3D.new()
	var mesh=BoxMesh.new()
	mesh.size=size
	part.mesh=mesh
	if not materials.has(color):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(color)
		materials[color]=m
	part.material_override=materials[color]
	parent.add_child(part)
	part.position=where
	return part

func signboard(parent,where,title):
	timber(parent,where,Vector3(1.72,.315,.095),"835333")
	var label=Label3D.new()
	parent.add_child(label)
	label.position=where+Vector3.BACK*.052
	label.text=title
	label.font_size=52
	label.pixel_size=.0039
	label.outline_size=4
	label.modulate=Color("ffe6ac")
	label.outline_modulate=Color("392212")

func setup(sim):
	cast=sim.cast
	crane=Node3D.new()
	add_child(crane)
	# Jib stands on the downstream edge of the cargo pier, outside the haul path.
	var wood="67412c"
	for x in [30.1,33.4]:
		timber(crane,Vector3(x,2.55,3.08),Vector3(.25,5.1,.25),wood)
		cast.pole(crane,Vector3(x,3.,3.08),Vector3(x+1.65,5.,3.08),.132,wood)
		for y in [.46,4.58]:timber(crane,Vector3(x,y,3.08),Vector3(.28,.16,.28),"393739")
	timber(crane,Vector3(33.85,5.1,3.08),Vector3(9.35,.28,.3),wood)
	timber(crane,Vector3(33.85,5.06,3.86),Vector3(9.35,.17,.16),"3d3630")
	for x in [29.4,31.6,33.4,35.6,38.33]:
		timber(crane,Vector3(x,5.23,3.48),Vector3(.15,.16,1.18),wood)
	signboard(crane,Vector3(31.75,4.58,3.22),"CUSTOMS   •   QUAY")
	hook=timber(crane,Vector3.ZERO,Vector3(.37,.31,.35),"413a32")
	cable=cast.pole(crane,Vector3.ZERO,U,.032,"b08a57")
	for i in 4:
		var link=cast.pole(crane,Vector3.ZERO,U,.019,"865f39")
		link.hide()
		slings.append(link)
	hoist(Vector3(30.8,3.6,3.86))
	# A sack for a baker, a cask for a bonded store. Both baker counters
	# have an open end accessible from the southern cross aisle.
	for i in [2,5]:
		var s=sim.world.stalls[i]
		bays.append(Vector3(s[0],.105,s[1]+1.61))
	# Leave the front doors and the household's entire interior in service.
	for store in [sim.business.by_key.west,sim.business.by_key.east]:
		var index=store.lot
		var e=sim.world.entries[index]
		var out=Vector3(e[3],0,e[4])
		var bay=Node3D.new()
		add_child(bay)
		bay.position=Vector3(e[1],.106,e[2])+U.cross(out)*1.89+out*.44
		bay.rotation.y=atan2(out.x,out.z)
		timber(bay,Vector3(0,.068,0),Vector3(1.78,.136,.77),wood)
		for side in [-1.,1.]:
			timber(bay,Vector3(side*.832,1.27,-.255),Vector3(.11,2.56,.11),wood)
			cast.pole(bay,Vector3(.832*side,1.75,-.25),Vector3(.832*side,2.5,.52),.06,wood)
		for j in 8:
			var board=timber(bay,Vector3((j-3.5)*.25,2.54,.18),Vector3(.246,.074,1.18),"543c2c")
			board.rotation.x=.14
		signboard(bay,Vector3(0,2.21,.48),store.name.to_upper())
		sideways.append(bay.basis.x)
		bays.append(bay.position+U*.14)
	# Six harbor staff and one receiving porter per registered shop.
	for i in 6+sim.business.SUPPLIES.size():
		var actor=cast.actor(self)
		var person={"home":0,"apprentice":false,"id":1350+i,"trade":"Stevedore","job":"Stevedore","age":30+i,"act":"Unloading","day":[[0,0,"Working"]],"idx":0,"speed":1.42,"routine":null,"height":1.,"dye":(5*i+2)%14,"look":["Peasant_Male_02" if i%2==0 else "Peasant_Male_01","Hair_0"+str(6+i%4),"Beard_02" if i%2 else ""]}
		cast.dress(actor,person)
		var motion=Motion.new(person)
		motion.route(person,5.)
		crew.append({"actor":actor,"motion":motion})
		actor.visible=false

func hoist(point):
	hook.position=Vector3(point.x,4.87,point.z)
	cable.position=(point+hook.position)*.5
	cable.scale.y=maxf(.01,4.87-point.y)

func sling(id,point,anchor,on):
	for j in 2:
		var part=slings[id*2+j]
		part.visible=on
		if not on:continue
		var start=point+Vector3((j-.5)*.4,.04,(id-.5)*.27)
		part.position=(start+anchor)*.5
		part.quaternion=Quaternion(U,start.direction_to(anchor))
		part.scale.y=start.distance_to(anchor)

func package(kind):
	var root=Node3D.new()
	add_child(root)
	var item=cast.prop(root,"Sack" if kind==0 else "Barrel",Vector3.ZERO)
	var box=item.mesh.get_aabb()
	var size=minf(.49/maxf(box.size.x,box.size.z),.68/box.size.y)
	item.scale=Vector3.ONE*size
	item.position=-(box.get_center()-U*box.size.y*.5)*size
	return root

func shipment(kind):
	if kind=="Ale":return package(1)
	if kind=="Flour" or kind=="Provisions":
		var bag=package(0)
		timber(bag,Vector3(0,.23,0),Vector3(.36,.064,.36),"a94a26" if kind=="Flour" else "46604a")
		return bag
	var parcel=Node3D.new()
	add_child(parcel)
	if kind=="Wares":
		for y in 4:timber(parcel,Vector3(0,.05+y*.103,0),Vector3(.55,.10,.41),"95613b")
		for side in [-1,1]:
			timber(parcel,Vector3(.19*side,.204,0),Vector3(.045,.425,.43),"553727")
	else:
		var metal=kind=="Iron"
		var colors=["667386","566274","758295"] if metal else ["bc8248","996133","ca9258"]
		for y in 4:
			for j in 3:
				timber(parcel,Vector3(0,.04+y*.083,(j-1)*.12),Vector3(.53 if metal else .76,.077,.111),colors[(y+j)%3])
		for side in [-1,1]:
			timber(parcel,Vector3(.178*side,.167,0),Vector3(.04,.346,.372),"423734")
	return parcel

func show_worker(i,where,heading,dist,clock,moving,loaded):
	var w=crew[i]
	var actor=w.actor
	actor.visible=true
	actor.position=where
	actor.rotation.y=atan2(heading.x,heading.z)
	var phase=w.motion.phase(dist+1.,dist+3.,false)
	cast.pose(actor,phase,float(moving),clock,"Unloading","",0.,0.,null,w.motion)
	if loaded:
		for side in [-1,1]:
			cast.reach_hand(actor,"_L" if side>0 else "_R",side,Vector3(.23*side,.99,.39),1.)
	return where+heading*.435+U*(.76+.018*sin(phase*2.))

func slot(i):
	if i<2:return bays[i]
	for j in [-1,0,1]:
		var at=bays[i]+sideways[i]*(.54*j)
		var free=true
		for item in stock[i]:
			if item.position.distance_to(at)<.1:free=false
		if free:return at
	return stock[i][0].position

func dispatch(i,kind):
	# Only the most recent intake is on the platform. Older lots
	# come from inside the warehouse when the platform is clear.
	var at=bays[i]
	if not stock[i].is_empty():
		var staged=stock[i].pop_back()
		if kind=="Ale":return staged
		at=staged.position
		staged.queue_free()
	var parcel=shipment(kind)
	parcel.position=at
	return parcel

func receive(i,parcel):
	var capacity=1 if i<2 else 3
	if stock[i].size()>=capacity:
		stock[i].pop_front().queue_free()
	stock[i].append(parcel)
	received[i]+=1
