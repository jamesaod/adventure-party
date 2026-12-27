extends "res://bellwick.gd"
## Stormbloom furniture is shared in neighbourhood batches. +Z points into the room.
const STOREY=3.18
const OCHRE=Color("bc803d")
const LINEN=Color("eddbaf")
const WALNUT=Color("53342a")
const BOARD=Color("976340")
const BRASS=Color("cd9a4b")
const CLOTH=[Color("944134"),Color("346562"),Color("385071"),Color("7d5725")]
var fixtures={}
var copies={}
# Store positions alongside the furniture so the light and the wick always match.
const BEDSIDE=Vector3(.715,1.207,-.51)
const CANDLE_BASE={"table":Vector3(-.49,.89,0),"desk":Vector3(-.49,.89,-.2),
	"books":Vector3(.32,1.01,.02),"hearth":Vector3(-.54,1.21,0)}
var light_sites={}
func register_lights(id,level,kind,pose):
	var floor_key=Vector2i(id,level)
	if not light_sites.has(floor_key):light_sites[floor_key]=[]
	var sites=light_sites[floor_key]
	if CANDLE_BASE.has(kind):
		sites.append(["candle",pose.translated_local(CANDLE_BASE[kind]+U*.27)])
	if kind=="hearth":sites.append(["fire",pose])
	if kind=="bed":
		for side in [-1.,1.]:
			sites.append(["lamp",pose.translated_local(BEDSIDE*Vector3(side,1.,1.))])


func fittings():
	var flame=ShaderMaterial.new()
	flame.shader=preload("res://storm_flame.gdshader")
	for variant in 4:
		var cloth=CLOTH[variant]
		for kind in ["bed","desk","books","chest","table","hutch","hearth","flight","rail"]:
			if variant>0 and kind in ["rail","flight"]:continue
			match kind:
				"bed":
					box(U*.31,1.52,.25,2.1,WALNUT,OAK)
					box(U*.53,1.47,.22,2.04,LINEN,LIME)
					box(U*.66+Z*.29,1.51,.12,1.52,cloth,LIME)
					box(U*.73-Z*.39,1.52,.04,.18,LINEN,LIME)
					for side in [-1.,1.]:
						box(Vector3(.37*side,.704,-.72),.63,.16,.39,LINEN,LIME)
						bed_lamp(BEDSIDE*Vector3(side,1.,1.))
						for end in [-1.,1.]:
							var p=X*.73*side+Z*end
							var h=1.28 if end<0 else .85
							box(p+U*h*.5,.09,h,.09,BOARD,OAK)
							lathe(p+U*h,.08,.035,.11,8,BRASS,FLAT)
					box(U*.8-Z*1.,1.5,.59,.091,BOARD,OAK)
					box(U*1.11-Z,1.55,.07,.12,WALNUT,OAK)
					mat_at(Z*1.51,2.12,.79,cloth)
				"chest":
					box(U*.31,1.13,.55,.53,BOARD,OAK)
					box(U*.59,1.18,.09,.56,WALNUT,OAK)
					for x in [-.42,.42]:box(X*x+U*.35,.07,.59,.575,IRON)
					box(U*.51+Z*.3,.135,.16,.042,BRASS)
				"books","hutch":
					for side in [-1.,1.]:box(X*side*.575+U*.51,.065,1.02,.45,WALNUT,OAK)
					for y in [.09,.54,.97]:
						box(U*y,1.245,.07,.46,BOARD,OAK)
						if kind=="hutch":
							for j in (2 if y>.9 else 4):
								var p=X*(.25*j-.37)+U*(y+.035)
								lathe(p,.082,.108,.2,10,cloth if j%2 else LINEN,LIME)
								lathe(p+U*.2,.108,.058,.096,10,cloth if j%2 else LINEN,LIME)
						elif y<.9:
							for j in 9:
								var h=.264+.036*((j+variant)%4)
								var p=X*(j*.108-.46)+U*(y+.035+h/2)
								box(p,.099,h,.28,[cloth,WALNUT,OCHRE,CLOTH[j%4]][j%4])
								box(p+Z*.142+U*.075,.09,.018,.01,BRASS)
					if kind=="books":candle(CANDLE_BASE[kind])
				"table","desk":
					var desk=kind=="desk"
					var center=-Z*.2 if desk else Vector3.ZERO
					var w=1.42 if desk else 1.72
					var d=.63 if desk else .83
					box(center+U*.84,w,.094,d,BOARD,OAK)
					for side in [-1.,1.]:
						for end in [-1.,1.]:
							box(center+U*.4+X*side*(w*.5-.11)+Z*end*(d*.5-.1),.092,.8,.092,WALNUT,OAK)
						if desk:
							if side>0:stool(Z*.32)
						else:
							stool(Z*side*.62)
							lathe(Z*side*.24+U*.89,.119,.143,.033,12,LINEN,LIME)
							lathe(Z*side*.235+U*.89+X*.26,.042,.063,.138,9,cloth,LIME)
					candle(CANDLE_BASE[kind])
					if desk:
						box(center+U*.902,.48,.018,.34,LINEN)
						for j in 4:box(center+X*.456+U*(.92+j*.061),.26,.055,.33,CLOTH[j])
					else:
						box(U*.894,.3,.009,.85,cloth)
						lathe(U*.89+X*.59,.091,.14,.19,10,cloth,LIME)
						lathe(U*1.08+X*.59,.14,.059,.11,10,cloth,LIME)
						mat_at(Vector3.ZERO,2.48,1.94,cloth)
				"hearth":
					box(U*.53-Z*.27,1.41,1.06,.12,DARK)
					box(U*.077,1.66,.15,.73,ROCK,ST)
					for side in [-1,1]:
						box(X*.62*side+U*.52,.28,.91,.59,ROCK,ST)
						beam(Vector3(-.36,.18,.1*side),Vector3(.36,.26,-.1*side),.115,WALNUT)
					for j in 4:
						beam(Vector3(-.365,.21+j*.041,-.06+j*.076),Vector3(.34,.28+j*.029,.19-j*.06),.083,WALNUT)
					box(U*.99,1.53,.25,.61,ROCK,ST)
					box(U*1.15,1.67,.1,.7,BOARD,OAK)
					lathe(Vector3(.52,1.21,0),.093,.12,.23,10,cloth,LIME)
					candle(CANDLE_BASE[kind])
				"flight":
					for j in 17:
						var p=Z*((j+.5)/17.)+U*(STOREY*(j+1)/17.)
						box(p-U*.033,1.16,.066,.063,BOARD,OAK)
						box(p-U*.117-Z*.026,1.135,.173,.009,WOOD,OAK)
					for signum in [-1.,1.]:
						var start=X*.533*signum
						var finish=start+Z+U*STOREY
						beam(start,finish,.114,WALNUT)
						beam(start+U*.95,finish+U*.95,.078,BOARD)
						for j in 9:
							box(start.lerp(finish,j/8.)+U*.48,.057,.97,.018,WOOD,OAK)
				"rail":
					for signum in [-1.,1.]:
						var p=X*.54*signum
						box(p+Z*.5+U*.94,.087,.086,1.,BOARD,OAK)
						for j in 10:box(p+Z*j*.1+U*.46,.06,.92,.017,WOOD,OAK)
					box(U*.94,1.15,.083,.026,BOARD,OAK)
					box(U*.46, .065,.93,.022,WOOD,OAK)
			var mesh=ArrayMesh.new()
			for id in surfaces:surfaces[id].commit(mesh,materials[id])
			if kind=="hearth":
				var flame_sheet=Batch.new()
				for side in [-1.,1.]:
					var p=Vector3(0,.21,.13)
					var edge=X*.478+Z*side*.089
					flame_sheet.put(p-edge,p+edge,p+edge+U*.61,p-edge+U*.61,Color.WHITE,-1.)
				var fire=ArrayMesh.new()
				flame_sheet.commit(fire,flame)
				fixtures["fire"]=fire
			fixtures[kind+str(variant)]=mesh
			surfaces.clear()

	# Emission and the actual fire sheets are separate from the static batches.
	lathe(Vector3.ZERO,.008,.027,.038,8,Color.WHITE,FLAT)
	lathe(U*.038,.027,0.,.082,8,Color.WHITE,FLAT)
	var hot=StandardMaterial3D.new()
	hot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color=Color(1.,.79,.38)
	hot.emission_enabled=true
	hot.emission=Color(1.,.6,.17)
	hot.emission_energy_multiplier=3.
	var wick=ArrayMesh.new()
	surfaces[FLAT].commit(wick,hot)
	fixtures["wick"]=wick
	surfaces.clear()

func bed_lamp(p):
	# A little pierced brass oil lamp cantilevered from the headpost.
	beam(p-U*.128-Z*.49,p-U*.128,.04,IRON,FLAT)
	beam(p-U*.29-Z*.49,p-U*.128-Z*.21,.028,IRON,FLAT)
	lathe(p-U*.146,.075,.114,.064,8,BRASS,FLAT)
	lathe(p-U*.082,.114,.052,.066,8,OCHRE,FLAT)
	lathe(p-U*.016,.052,.052,.018,8,IRON,FLAT)
	for i in 4:
		var post=p+radial((i+.5)*PI*.5)*.092
		beam(post-U*.069,post+U*.177,.012,IRON,FLAT)
	lathe(p+U*.172,.128,.052,.062,8,BRASS,FLAT)
	lathe(p+U*.234,.052,.045,.037,8,IRON,FLAT)

func stool(p):
	box(p+U*.44,.39,.07,.38,BOARD,OAK)
	for side in [-1.,1.]:box(p+U*.21+X*side*.15,.063,.42,.32,WOOD,OAK)

func candle(p):
	lathe(p,.098,.086,.04,10,BRASS,FLAT)
	lathe(p+U*.04,.044,.04,.214,9,LINEN,FLAT)
	lathe(p+U*.254,.007,.006,.021,6,DARK,FLAT)

func mat_at(p,w,d,cloth):
	box(p+U*.009,w,.016,d,cloth,LIME)
	for s in [-1,1]:
		box(p+U*.018+Z*s*(d/2-.08),w-.12,.005,.034,LINEN)
		box(p+U*.018+X*s*(w/2-.08),.034,.005,d-.12,LINEN)

func furnish(kind,variant,pose):
	var key=kind+str(variant)
	var cell=Vector2i(floori(pose.origin.x/36.),floori(pose.origin.z/36.))
	if not copies.has(cell):copies[cell]={}
	var tile=copies[cell]
	if not tile.has(key):tile[key]=[]
	tile[key].append(pose)

func furnish_city():
	for tile in copies.values():
		for key in tile:
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=fixtures[key]
			mm.instance_count=tile[key].size()
			for i in mm.instance_count:mm.set_instance_transform(i,tile[key][i])
			var group=MultiMeshInstance3D.new()
			group.multimesh=mm
			group.visibility_range_end=76.
			add_child(group)
	copies.clear()
