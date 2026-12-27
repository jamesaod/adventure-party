extends Node3D
## Local X follows the shop counter. +Z faces the customer.
const U=Vector3.UP
const WOOD="5c3727"
const OAK="905a32"
const BRASS="cc994e"
const IRON="434349"
const STONE="7a6150"
var timber
var cast
var palette={"west":"38505c","east":"536651","smith":"73382a","baker":"b26a32","merchant":"2f594e","tavern":"803d37","cooper":"5a4637","inn":"364968"}

func box(parent,pos,size,color):
	return timber.timber(parent,pos,size,color)

func frame(data,interior):
	var root=Node3D.new()
	interior.add_child(root)
	root.position=Vector3(data[0],.104,data[1])
	root.rotation.y=atan2(-data[3],data[2])
	return root

func block(root,size):
	var body=StaticBody3D.new()
	root.add_child(body)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	shape.position.y=size.y*.5
	body.add_child(shape)

func prop(parent,kind,p,width):
	var item=cast.prop(parent,kind,p)
	var bounds=item.mesh.get_aabb()
	var scale_factor=width/maxf(bounds.size.x,bounds.size.z)
	item.scale=Vector3.ONE*scale_factor
	item.position-=(bounds.get_center()-U*bounds.size.y*.5)*scale_factor
	return item

func plaque(root,at,caption,height,ink="ffdfa2"):
	var label=Label3D.new()
	root.add_child(label)
	label.text=caption
	label.font_size=64
	label.pixel_size=height/64.
	label.outline_size=4
	label.outline_modulate=Color("23130c")
	label.modulate=Color(ink)
	label.position=at
	return label

func exterior(town,s):
	var door=Node3D.new()
	add_child(door)
	door.transform=town.entrances[s.lot]
	var color=palette[s.key]
	for side in [-1.,1.]:
		box(door,Vector3(.76*side,2.49,.41),Vector3(.058,.15,.44),IRON)
	box(door,Vector3(0,2.435,.62),Vector3(1.96,.36,.085),WOOD)
	box(door,Vector3(0,2.435,.668),Vector3(1.86,.297,.018),color)
	for y in [2.31,2.56]:box(door,Vector3(0,y,.68),Vector3(1.79,.014,.02),BRASS)
	plaque(door,Vector3(0,2.44,.685),s.name.to_upper(),.14)
	box(door,Vector3(.82,1.56,.25),Vector3(.51,.19,.075),WOOD)
	s.sign=plaque(door,Vector3(.82,1.56,.295),"OPEN",.098)

func mug(root,p):
	cast.pole(root,p,p+U*.176,.079,"a0653c")
	cast.pole(root,p+U*.16,p+U*.18,.08,BRASS)
	box(root,p+Vector3(.085,.084,0),Vector3(.055,.08,.038),BRASS)

func loaf(root,p):
	var bread=prop(root,"Flatbread",p,.36)
	bread.scale.z*=.72
	bread.scale.y*=1.18
	return bread

func hearth(root,forge):
	for y in 7:
		for j in 4:
			if y in [3,4] and j in [1,2]:continue
			var brick=box(root,Vector3((j-1.5)*.385,.125+y*.25,0),Vector3(.381,.245,.63),["78483a","94553b","895544","704736"][(y+j%3)%4])
			if j in [0,3]:brick.position.z=.012
	box(root,Vector3(0,1.,-.22),Vector3(.82,.55,.12),"241714")
	box(root,Vector3(0,1.77,0),Vector3(1.64,.094,.65),STONE)
	box(root,Vector3(0,2.315,0),Vector3(.69,1.02,.47),STONE)
	for j in 6:
		var pt=Vector3((j-2.5)*.106,.78,.13)
		cast.pole(root,pt,pt+U*(.14+.09*sin(j*4.)),.077,"ff8b31" if forge else "ed6422",true)
	var light=OmniLight3D.new()
	root.add_child(light)
	light.position=Vector3(0,1.,.45)
	light.light_color=Color("ff8a39")
	light.omni_range=2.65
	light.light_energy=1.26
	light.distance_fade_enabled=true
	light.distance_fade_begin=15.

func rack(root,s,j):
	block(root,Vector3(1.65,1.83,.66))
	if j==0 and s.key in ["baker","smith"]:
		hearth(root,s.key=="smith")
		return
	if s.kind=="Warehouse" or s.key=="cooper" or (j==0 and s.key=="tavern"):
		for k in 2:
			for y in 2:
				var barrel=prop(root,"Barrel",Vector3((k-.5)*.76,.01+y*.86,0),.644)
				barrel.scale.y=.85/barrel.mesh.get_aabb().size.y
		box(root,Vector3(0,.86,0),Vector3(1.62,.045,.65),WOOD)
		if s.key=="cooper":
			for k in 6:box(root,Vector3((k-2.5)*.176,.92,.28),Vector3(.13,1.84,.05),OAK if k%2 else WOOD)
		return
	for x in [-.77,.77]:box(root,Vector3(x,.94,0),Vector3(.09,1.88,.62),WOOD)
	box(root,Vector3(0,1.,-.27),Vector3(1.54,1.87,.072),WOOD)
	for y in 4:
		var at=U*(.136+y*.57)
		box(root,at,Vector3(1.62,.08,.63),OAK)
		if y==3:break
		for k in 4:
			var p=at+Vector3((k-1.5)*.35,.047,.025)
			match s.key:
				"inn","tavern":
					mug(root,p)
					if k%2==0:cast.pole(root,p+Vector3(.145,0,0),p+Vector3(.145,.35,0),.068,"395342")
				"baker":
					if y==0:prop(root,"Sack",p,.33)
					else:loaf(root,p)
				"smith":
					for n in 3:box(root,p+U*(.04+.082*n),Vector3(.26,.074,.18),IRON)
				_:prop(root,["Basket","Cabbage","Apple","Sack"][(j+k+y)%4],p,.29)

func build(sim,s):
	timber=sim.trade.goods
	cast=sim.cast
	exterior(sim.town,s)
	s.interior=Node3D.new()
	add_child(s.interior)
	var root=frame(s.counter,s.interior)
	var w=s.counter[4]
	block(root,Vector3(w,.95,.78))
	box(root,U*.46,Vector3(w-.08,.92,.7),WOOD)
	for k in 12:
		box(root,Vector3((k-5.5)*(w-.1)/12.,.48,.36),Vector3((w-.1)/12.-.01,.76,.04),OAK if k%3 else "82512d")
	for y in [.095,.82]:box(root,Vector3(0,y,.37),Vector3(w,.092,.056),WOOD)
	box(root,U*.92,Vector3(w,.095,.78),"ab7548")
	box(root,Vector3(0,.55,.4),Vector3(.78,.815,.022),palette[s.key])
	box(root,Vector3(0,.205,.417),Vector3(.78,.041,.015),BRASS)
	plaque(root,Vector3(0,.62,.42),s.kind,.094)
	var lamp=OmniLight3D.new()
	root.add_child(lamp)
	lamp.position=Vector3(.18,2.37,.62)
	lamp.omni_range=5.4
	lamp.light_color=Color("ffd4a0")
	lamp.light_energy=1.38
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=17.
	s.lamp=lamp
	s.display=[]
	var work=U*.97
	match s.key:
		"smith":
			box(root,work+U*.09,Vector3(.29,.18,.21),IRON)
			box(root,work+U*.205,Vector3(.56,.11,.244),IRON)
			cast.pole(root,work+Vector3(.25,.21,0),work+Vector3(.43,.23,0),.069,IRON)
			for i in 3:s.display.append(box(root,work+Vector3(.68,.041+.08*i,0),Vector3(.28,.074,.18),"6a7278"))
		"cooper":
			prop(root,"Barrel",work+Vector3(.62,0,0),.39)
			for i in 4:s.display.append(box(root,work+Vector3(-.4,.029+i*.058,0),Vector3(.96,.05,.16),WOOD if i%2 else OAK))
		"baker":
			for i in 5:s.display.append(loaf(root,work+Vector3((i-2)*.36,0,.146)))
			prop(root,"Basket",work+Vector3(.61,0,-.14),.38)
		"merchant":
			for i in 6:s.display.append(prop(root,["Apple","Cabbage","Basket"][i%3],work+Vector3((i-2.5)*.30,0,.095),.255))
		"inn","tavern":
			for i in 4:mug(root,work+Vector3((i-1.5)*.25,0,.075))
			loaf(root,work+Vector3(-.7,0,.07))
			if s.key=="inn":
				box(root,work+Vector3(.73,.032,0),Vector3(.52,.064,.32),"57362a")
				box(root,work+Vector3(.73,.07,0),Vector3(.485,.022,.3),"ead39c")
		_:
			prop(root,"Sack",work+Vector3(-.72,0,0),.39)
			box(root,work+Vector3(0,.02,0),Vector3(.39,.04,.27),"ead39c")
			for i in 3:s.display.append(prop(root,"Barrel",work+Vector3(.38+.26*i,0,0),.24))
	for j in s.racks.size():rack(frame(s.racks[j],s.interior),s,j)

