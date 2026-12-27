extends Node3D
## Coordinates in metres. Local +Z points along the team's direction of travel.
var horse=Node3D.new()
var body=Node3D.new()
var neck=Node3D.new()
var tail=Node3D.new()
var load_bed=Node3D.new()
var driver
var legs=[]
var wheels=[]
var links=[]
var hoof_players=[]
var rolling=AudioStreamPlayer3D.new()
var travel=0.
var speed=0.
var odometer=0.
var wagon=false
var number=0
var material=StandardMaterial3D.new()
var st=SurfaceTool.new()
var coat
var dark
var leather=Color("3b251d")
var iron=Color("ab8856")
var base=Vector2.ZERO
var forward=Vector2.RIGHT
var rear=Vector2.ZERO
var stride=1.65
var audible=false

# Flat-shaded elliptical sections, in cross-sections of Y or Z.
func start():
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

func face(a,b,c,center,color):
	var normal=(b-a).cross(c-a)
	if normal.length_squared()<.000000000001:return
	var reverse=normal.dot(a-center)<0.
	normal=normal.normalized()*(-1. if reverse else 1.)
	for point in ([a,b,c] if reverse else [a,c,b]):
		st.set_color(color.srgb_to_linear())
		st.set_normal(normal)
		st.add_vertex(point)

func loft(rows,color,vertical=false,n=10):
	var prev=[]
	var prior=Vector3.ZERO
	for j in rows.size():
		var r=rows[j]
		var center=Vector3(r[0],r[1],r[2])
		var ring=[]
		for i in n:
			var t=i*TAU/n
			ring.append(center+Vector3.RIGHT*r[3]*cos(t)+(Vector3.BACK if vertical else Vector3.UP)*r[4]*sin(t))
		for i in n:
			if j>0:
				var mid=(center+prior)*.5
				face(prev[i-1],prev[i],ring[i],mid,color)
				face(prev[i-1],ring[i],ring[i-1],mid,color)
			if j==0:face(center,ring[i],ring[i-1],Vector3(rows[1][0],rows[1][1],rows[1][2]),color)
			if j==rows.size()-1:face(center,ring[i],ring[i-1],prior,color)
		prev=ring
		prior=center

func finish(parent):
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	parent.add_child(node)
	return node

func build_horse():
	add_child(horse)
	horse.add_child(body)
	body.add_child(neck)
	body.add_child(tail)
	coat=Color(["924524","503127","ad9581","623520"][number%4])
	dark=Color("241b1a") if number!=2 else Color("4e4039")
	start()
	loft([[0,1.21,-.95,.09,.17],[0,1.24,-.8,.29,.32],[0,1.23,-.55,.37,.405],[0,1.21,-.29,.34,.356],[0,1.19,.04,.363,.39],[0,1.23,.37,.354,.407],[0,1.24,.59,.31,.366],[0,1.2,.78,.17,.25],[0,1.2,.815,.085,.117]],coat)
	for side in [-1,1]:
		loft([[side*.205,.78,-.63,.103,.126],[side*.21,1.13,-.61,.17,.297],[side*.20,1.38,-.55,.146,.242],[side*.17,1.54,-.57,.081,.155]],coat,true)
		loft([[side*.19,.83,.48,.094,.108],[side*.203,1.11,.46,.145,.18],[side*.171,1.45,.48,.124,.156]],coat,true)
	# Harness, saddle pad, girth, brass rings.
	loft([[0,1.22,-.23,.365,.38],[0,1.22,.08,.39,.421]],Color(["354659","733b2e","465641","704431"][number%4]))
	loft([[0,1.22,-.12,.389,.414],[0,1.22,-.032,.396,.426]],leather)
	loft([[0,1.23,.433,.374,.426],[0,1.235,.548,.358,.417]],leather)
	for s in [-1,1]:
		loft([[s*.378,1.17,-.105,.036,.063],[s*.378,1.17,-.043,.036,.063]],iron)
	finish(body)
	neck.position=Vector3(0,1.4,.46)
	start()
	loft([[0,-.23,.028,.26,.284],[0,.056,.074,.244,.34],[0,.318,.218,.18,.254],[0,.553,.39,.144,.186],[0,.645,.473,.115,.116]],coat,true)
	loft([[0,-.02,-.242,.121,.102],[0,.18,-.163,.124,.077],[0,.41,.09,.092,.123],[0,.612,.277,.076,.106],[0,.683,.465,.059,.091]],dark,true)
	# A sloping forehead, deeper jaw, tapered muzzle and nostrils.
	loft([[0,.50,.337,.09,.113],[0,.502,.515,.172,.194],[0,.489,.636,.15,.172],[0,.382,.784,.114,.139],[0,.273,.922,.107,.107],[0,.234,.979,.085,.079]],coat)
	loft([[0,.282,.902,.113,.111],[0,.233,.997,.107,.091],[0,.23,1.026,.076,.055]],coat.darkened(.38))
	if number%2==0:
		loft([[0,.649,.65,.05,.034],[0,.517,.806,.03,.026],[0,.371,.938,.019,.02]],Color("ead6b8"),false,6)
	for s in [-1,1]:
		loft([[s*.078,.611,.454,.062,.079],[s*.105,.728,.478,.044,.045],[s*.128,.823,.51,.007,.006]],coat,true,6)
		loft([[s*.148,.53,.585,.029,.036],[s*.148,.53,.644,.022,.03]],Color("191515"),false,8)
		loft([[s*.096,.267,.961,.022,.03],[s*.095,.267,.995,.018,.021]],Color("261b19"))
		loft([[s*.107,.204,.859,.031,.04],[s*.107,.204,.891,.031,.04]],iron)
		loft([[s*.114,.215,.868,.018,.025],[s*.176,.42,.532,.02,.023],[s*.117,.66,.425,.018,.025]],leather,true,6)
	loft([[0,.324,.835,.119,.138],[0,.291,.899,.121,.128]],leather)
	finish(neck)
	tail.position=Vector3(0,1.45,-.851)
	start()
	loft([[0,.03,0,.065,.06],[0,-.16,-.118,.095,.08],[0,-.56,-.2,.074,.065],[0,-.92,-.28,.112,.068],[0,-1.02,-.32,.044,.048]],dark,true)
	finish(tail)
	for i in 4:
		var bones=[]
		for j in 2:
			start()
			var r=.124 if j==0 else .061
			loft([[0,-.068,0,r*.82,r*.96],[0,.09,0,r,r*1.18],[0,.31,0,r*.95,r*1.13],[0,.81,0,.052,.057],[0,.97,0,.068,.076],[0,1.064,0,.045,.051]],coat if j==0 else (Color("d8c5aa") if i==number%4 else coat.darkened(.28)),true,8)
			bones.append(finish(horse))
		start()
		loft([[0,0,.026,.087,.121],[0,.081,.008,.075,.092],[0,.102,0,.057,.065]],dark,true,8)
		loft([[0,.087,0,.055,.063],[0,.195,-.033,.06,.059]],coat.darkened(.25),true,8)
		bones.append(finish(horse))
		legs.append(bones)

func span(part,a,b):
	part.position=a
	var delta=b-a
	part.quaternion=Quaternion(Vector3.UP,delta.normalized())
	part.scale=Vector3(1.,delta.length(),1.)

func rod(parent,radius,color):
	start()
	loft([[0,0,0,radius,radius],[0,1,0,radius,radius]],color,true,6)
	return finish(parent)

func setup(sim,id):
	number=id
	wagon=id%2==1
	material.vertex_color_use_as_albedo=true
	material.roughness=.93
	build_horse()
	add_child(load_bed)
	var cast=sim.cast
	var offset=Vector3(0,.033,.84) if wagon else Vector3.ZERO
	var kind="Wagon" if wagon else "Cart"
	cast.prop(load_bed,kind,offset)
	var parts=[["Wheel_Left",-.726,.49,0.],["Wheel_Right",.732,.49,0.]]
	if wagon:parts=[["Wheel_BL",.591,.455,-1.467],["Wheel_BR",-.626,.455,-1.476],["Wheel_FL",.626,.455,-.241],["Wheel_FR",-.591,.455,-.25]]
	for part in parts:
		wheels.append(cast.prop(load_bed,kind+"_01_"+part[0],offset+Vector3(part[1],part[2],part[3])))
	var seat_height=1.02 if not wagon else 1.26
	var seat_z=.59 if not wagon else .69
	start()
	loft([[0,seat_height-.1,seat_z-.2,.57,.099],[0,seat_height-.1,seat_z+.2,.57,.099]],Color("754325"),false,8)
	for s in [-1,1]:
		loft([[s*.38,.603,seat_z,.062,.081],[s*.38,seat_height-.096,seat_z,.062,.081]],Color("55341d"),true,6)
	finish(load_bed)
	driver=cast.actor(load_bed)
	var look=["Peasant_Male_01","Hair_08","Beard_03"] if not wagon else ["Peasant_Female_02","Hair_03",""]
	cast.dress(driver,{"height":1.,"dye":(number*4+2)%15,"look":look})
	driver.position=Vector3(0,seat_height+.095-cast.joints[cast.indices.Hips].y,seat_z)
	driver.set_bone_pose_rotation(cast.indices.Spine_01,Quaternion(Vector3.RIGHT,.1))
	for s in [-1,1]:
		var suffix="_L" if s>0 else "_R"
		driver.set_bone_pose_rotation(cast.indices["UpperLeg"+suffix],Quaternion(Vector3.RIGHT,-1.43))
		driver.set_bone_pose_rotation(cast.indices["LowerLeg"+suffix],Quaternion(Vector3.RIGHT,1.34))
		var hand=Vector3(s*.185,1.21,.46)
		cast.reach_hand(driver,suffix,s,hand,1.)
		links.append([rod(self,.043,Color("714124")),load_bed,Vector3(s*.399,.662,.79),body,Vector3(s*.37,1.166,.49)])
		links.append([rod(self,.012,leather),driver,hand,body,Vector3(s*.415,1.36,.40)])
		links.append([rod(self,.012,leather),body,Vector3(s*.415,1.36,.40),neck,Vector3(s*.12,.21,.86)])
	load_bed.add_child(rolling)
	rolling.stream=sim.night.ambience.clips["cart3" if wagon else "cart1"]
	rolling.unit_size=4.
	rolling.max_distance=26.
	rolling.max_db=-8.
	for i in 4:
		var step=AudioStreamPlayer3D.new()
		horse.add_child(step)
		step.stream=sim.night.ambience.clips["hoof"+str(i)]
		step.unit_size=4.
		step.max_distance=23.
		step.max_db=-8.
		hoof_players.append(step)

func hush():
	rolling.stop()
	for foot in hoof_players:foot.stop()

func animate(sim,advance,dt):
	var old_phase=odometer/stride
	odometer+=advance
	var cycle=odometer/stride
	var phase=TAU*fposmod(cycle,1.)
	var weight=clampf(speed/1.32,0.,1.)
	var bob=.021*cos(phase*2.)*weight
	body.position=Vector3(.017*sin(phase)*weight,bob,0.)
	neck.rotation.x=.062*sin(phase*2.)*weight+.013*sin(sim.time*12.)
	tail.rotation.z=.16*sin(phase+.3)*weight
	driver.set_bone_pose_rotation(sim.cast.indices.Head,Quaternion(Vector3.UP,.17*sin(sim.time*5.+number)))
	var hearing=dt>0. and not sim.night.muted and sim.night.listener_room<0 and speed>.1 and horse.position.distance_squared_to(sim.town.cam.global_position)<31.*31.
	if hearing:
		rolling.volume_db=(-19. if sim.night.speech.playing else -10.)+linear_to_db(weight)
		rolling.pitch_scale=.71+.31*weight
		if not rolling.playing:rolling.play(fposmod(odometer,rolling.stream.get_length()))
	elif audible:hush()
	audible=hearing
	for wheel in wheels:wheel.rotation.x=odometer/.49
	for link in links:span(link[0],link[1].global_transform*link[2],link[3].global_transform*link[4])
	for i in 4:
		var s=1 if i<2 else -1
		var front=i%2==1
		var hip=Vector3(s*.212,1.045+bob,.49 if front else -.6)
		# Four-beat lateral walk. A planted hoof moves back exactly one
		# metre for each metre travelled until the swing and recovery.
		var t=fposmod(cycle-i*.25,1.)
		var swing=clampf((t-.56)/.44,0.,1.)
		var lift=sin(PI*swing)*weight
		var reach=(.28-t+smoothstep(0.,1.,swing))*stride*weight
		var foot=Vector3(s*.215,.19*lift*lift,hip.z+reach+(.054 if front else -.045))
		var ankle=foot+Vector3(0,.155,-.033)
		var delta=ankle-hip
		var bend=Vector3(0.,-delta.z,delta.y).normalized()*(-1. if front else 1.)
		var knee=(ankle+hip)*.5+bend*sqrt(maxf(.0004,.524*.524-.25*delta.length_squared()))*((.24+.7*lift) if front else .77)
		span(legs[i][0],hip,knee)
		span(legs[i][1],knee,ankle)
		legs[i][2].position=foot
		if hearing and floori(cycle-i*.25)>floori(old_phase-i*.25):
			var step=hoof_players[i]
			step.position=foot
			step.volume_db=-6. if not sim.night.speech.playing else -14.
			step.pitch_scale=.94+.03*i
			step.play()
			if sim.freight.testing:sim.freight.hooves+=1



