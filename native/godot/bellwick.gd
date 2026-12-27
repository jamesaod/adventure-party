extends Node3D
## Bellwick. All dimensions are metres. Local +Z is the front of a building.
signal finished
const ST=0
const LIME=1
const TILE=2
const OAK=3
const ROAD=4
const BRICK=5
const FIELD=6
const FLAG=7
const WATER=8
const FLAT=9
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const ROCK=Color("b5aa95")
const PALE=Color("ebdbb9")
const WOOD=Color("68442f")
const IRON=Color("362e28")
const DARK=Color("211c20")
const ROOFS=["a0492d","b55833","92462f","555262","605958","7b4940"]
const PLASTER=["f6e3b9","f1c985","e5af76","ece1d0","dc9c79","ffe6ab"]
const SHUTTERS=["415f56","854632","615849","596370","476256","694233"]
var rng=RandomNumberGenerator.new()
var surfaces={}
var materials=[]
var faces=PackedVector3Array()
var frame=Transform3D.IDENTITY
var detail=false
var homes=0
var triangles=0
var cam=Camera3D.new()
var player=CharacterBody3D.new()
var yaw=0.0
var pitch=0.05
var drag=false
var overhead=false
var span=277.0
var focus=Vector3.ZERO
var old_aa
var hud=Label.new()
var seed_id=7141
var spokes=[]
var reflection=SubViewport.new()
var reflected=Camera3D.new()
var views=[]
var view_id=0

func textures():
	var bytes=FileAccess.get_file_as_bytes("res://bellwick_materials.bin")
	var scale=512*512*4
	for i in 8:
		var image=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,bytes.slice(i*scale,(i+1)*scale))
		image.generate_mipmaps()
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://bellwick.gdshader")
		mat.set_shader_parameter("relief",ImageTexture.create_from_image(image))
		mat.set_shader_parameter("masonry",i in [ST,ROAD,BRICK,FLAG])
		materials.append(mat)
	var water=ShaderMaterial.new()
	water.shader=preload("res://bellwick_water.gdshader")
	water.set_shader_parameter("ripple",materials[LIME].get_shader_parameter("relief"))
	materials.append(water)
	var flat=StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo=true
	flat.cull_mode=BaseMaterial3D.CULL_DISABLED
	flat.roughness=1
	materials.append(flat)
	var leaves=ShaderMaterial.new()
	leaves.shader=preload("res://bellwick_leaf.gdshader")
	var img=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,bytes.slice(8*scale,9*scale))
	img.generate_mipmaps()
	leaves.set_shader_parameter("leaves",ImageTexture.create_from_image(img))
	materials.append(leaves)

class Batch:
	var pos=PackedVector3Array()
	var normal=PackedVector3Array()
	var uv=PackedVector2Array()
	var color=PackedColorArray()
	var idx=PackedInt32Array()
	func put(a,b,c,d,tint,scale):
		var n=(b-a).cross(c-a).normalized()
		var i=pos.size()
		var w=1. if scale<0 else a.distance_to(b)/scale
		var h=1. if scale<0 else a.distance_to(d if d!=null else c)/scale
		pos.append(a);pos.append(b);pos.append(c)
		uv.append(Vector2.ZERO);uv.append(Vector2(w,0));uv.append(Vector2(w,h) if d!=null else Vector2((c-a).dot((b-a).normalized())/scale,(c-a).cross((b-a).normalized()).length()/scale))
		idx.append(i);idx.append(i+2);idx.append(i+1)
		for k in 3:
			color.append(tint);normal.append(n)
		if d!=null:
			pos.append(d);uv.append(Vector2(0,h));color.append(tint);normal.append(n)
			idx.append(i);idx.append(i+3);idx.append(i+2)
	func commit(mesh,mat):
		var arr=[]
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=pos
		arr[Mesh.ARRAY_NORMAL]=normal
		arr[Mesh.ARRAY_TEX_UV]=uv
		arr[Mesh.ARRAY_COLOR]=color
		arr[Mesh.ARRAY_INDEX]=idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)
func flush():
	for near in [false,true]:
		var mesh=ArrayMesh.new()
		for id in surfaces:
			if (id>=20)!=near: continue
			if id==WATER:
				var canal=MeshInstance3D.new()
				var wm=ArrayMesh.new()
				surfaces[id].commit(wm,materials[WATER])
				canal.mesh=wm
				canal.layers=2
				canal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(canal)
				continue
			var batch=surfaces[id]
			if id in [ROAD,FIELD,FLAG]:
				for j in batch.pos.size():
					var p=batch.pos[j]
					if abs(batch.normal[j].y)>.95:batch.uv[j]=Vector2(p.x,p.z)/(12. if id==FIELD else 3.5)
			triangles+=batch.idx.size()/3
			batch.commit(mesh,materials[id%20])
		if mesh.get_surface_count():
			var chunk=MeshInstance3D.new()
			chunk.mesh=mesh
			if near: chunk.visibility_range_end=108
			add_child(chunk)
	surfaces.clear()
func quad(a,b,c,d,col,mat=FLAT):
	var id=mat+20 if detail else mat
	if not surfaces.has(id): surfaces[id]=Batch.new()
	surfaces[id].put(frame*a,frame*b,frame*c,frame*d if d!=null else null,col.srgb_to_linear() if mat==FLAT else col,[3.5,3.2,3.3,1.8,3.5,3.4,12.,3.,1.,1.,-1.][mat])
func box(p,w,h,d,col,mat=FLAT):
	var a=p-X*w*.5-U*h*.5-Z*d*.5
	var b=a+X*w
	var c=b+Z*d
	var e=a+Z*d
	var v=U*h
	quad(e,c,c+v,e+v,col,mat)
	quad(b,a,a+v,b+v,col,mat)
	quad(a,e,e+v,a+v,col,mat)
	quad(c,b,b+v,c+v,col,mat)
	quad(e+v,c+v,b+v,a+v,col,mat)
	quad(a,b,c,e,col,mat)
func beam(a,b,w,col,mat=OAK):
	var prev=frame
	var v=(b-a).normalized()
	var right=v.cross(Z if abs(v.z)<.95 else X).normalized()
	frame=prev*Transform3D(Basis(right,v,right.cross(v)),(a+b)*.5)
	box(Vector3.ZERO,w,a.distance_to(b)+.02,w,col,mat)
	frame=prev
func block(a,b):
	var p=frame*a
	var q=frame*b
	for v in [p,q,q+U*3,p,q+U*3,p+U*3]: faces.append(v)
func fence_rect(w,d):
	var p=X*w/2.
	var q=Z*d/2.
	block(q-p,q+p);block(q+p,p-q);block(p-q,-p-q);block(-p-q,q-p)
func randf2(a,b):return rng.randf_range(a,b)
func pick(list):return list[rng.randi_range(0,list.size()-1)]
func tint(col):return col*randf2(.87,1.06)
func radial(t):return Vector3(sin(t),0,cos(t))
func place(p,angle):
	frame=Transform3D(Basis(U,angle),p)
func lathe(p,r,s,h,n,col,mat=ST):
	for i in n:
		var a=radial(TAU*i/n)
		var b=radial(TAU*(i+1)/n)
		quad(p+r*a,p+r*b,p+s*b+U*h,p+s*a+U*h if s>0 else null,col,mat)
		if s>0: quad(p+U*h,p+U*h+s*a,p+U*h+s*b,null,col,mat)
func arch(p,r,h,col,depth,filled=true):
	# Half round stone voussoirs, springing from the jambs.
	var t=r*.23
	for sign in [-1,1]:
		box(p+X*sign*(r+t/2)+U*h/2,t,h,depth,col,ST)
	if filled: box(p+U*h*.5-Z*.04,2*r,h,.07,DARK)
	var k=p+U*h
	for i in 12:
		var a=X*cos(PI*i/12)+U*sin(PI*i/12)
		var b=X*cos(PI*(i+1)/12)+U*sin(PI*(i+1)/12)
		var z=Z*depth*.5
		quad(k+a*r+z,k+a*(r+t)+z,k+b*(r+t)+z,k+b*r+z,tint(col),ST)
		quad(k+a*r-z,k+a*r+z,k+b*r+z,k+b*r-z,col.darkened(.25),ST)
		if filled:quad(k,k+a*r,k+b*r,null,DARK)
func door(p,paint):
	arch(p+Z*.09,.65,1.76,PALE,.24)
	box(p+U*.92+Z*.12,1.22,1.7,.08,paint,OAK)
	for i in 6:
		box(p+X*(i-2.5)*.197+U*.94+Z*.18,.186,1.65,.04,tint(paint),OAK)
	for i in [0.38,1.42]:box(p+U*i+Z*.216,1.12,.077,.05,IRON)
	box(p+X*.39+U*.93+Z*.23,.095,.12,.1,Color("d39944"))
	box(p+Z*.26+U*.067,1.76,.15,.58,ROCK,ST)
func window(p,paint,shutter=true):
	box(p+Z*.055,1.25,1.58,.12,IRON)
	quad(p-X*.5-U*.66+Z*.121,p+X*.5-U*.66+Z*.121,p+X*.5+U*.66+Z*.121,p-X*.5+U*.66+Z*.121,[Color("25323b"),Color("283436"),Color("1b2027"),Color("464134")][rng.randi_range(0,3)])
	box(p+Z*.145,.061,1.39,.06,WOOD)
	for h in [-.23,.23]:box(p+U*h+Z*.15,1.06,.046,.05,WOOD)
	box(p-U*.82+Z*.12,1.43,.12,.36,PALE,ST)
	box(p+U*.82+Z*.085,1.39,.14,.23,WOOD,OAK)
	if shutter:
		for side in [-1,1]:
			var q=p+X*.918*side+Z*.108
			box(q,.51,1.47,.1,paint,OAK)
			for y in [-.52,.52]:box(q+U*y+Z*.065,.52,.084,.055,paint.darkened(.2))
func shrub(p,r,col):
	for i in 9:
		var q=p+radial(i*2.4)*randf2(.12,.69)*r+U*randf2(-.47,.47)*r
		var c=col*randf2(.75,1.3)
		var rad=r*randf2(.32,.56)
		for j in 3:
			var right=radial(i*1.87+j*1.047)*rad*1.6
			var up=(U+right.normalized().cross(U)*(.62 if j%2 else -.67))*rad*1.39
			quad(q-right-up,q+right-up,q+right+up,q-right+up,c,10)
func tree(p,r):
	lathe(p,.29,.15,4.5,7,WOOD,OAK)
	for i in 4:
		var tip=p+radial(i*2.4)*r*.56+U*(4.1+i*.49)
		beam(p+U*2.2,tip,.18,WOOD)
		shrub(tip,r*.75,pick([Color("768438"),Color("58662c"),Color("92a047")]))
func garden(p):
	lathe(p,.22,.36,.55,8,Color("ab5738"),LIME)
	lathe(p+U*.48,.39,.39,.085,8,Color("a35738"))
	shrub(p+U*.85,.53,Color("69783b"))
	for i in 9:
		box(p+radial(i*2.4)*randf2(.21,.43)+U*randf2(.85,1.3),.115,.12,.1,pick([Color("e54b52"),Color("f3b574")]))
func roof(w,d,h,r,col,wall,mat):
	var a=U*(h+r)
	var f=Z*(d*.5+.29)
	for s in [-1,1]:
		var e=U*(h-.16)+X*s*(w*.5+.34)
		quad(e+f,e-f,a-f,a+f,col,TILE)
		beam(e+f,e-f,.16,WOOD)
		beam(e+f,a+f,.14,WOOD)
		beam(e-f,a-f,.14,WOOD)
		var end=Z*d*.5*s
		quad(end+U*h-X*w*.5,end+U*h+X*w*.5,end+a,null,wall,mat)
	beam(a+f,a-f,.19,col,TILE)
func house(w,d,floors,canal=false):
	homes+=1
	var base=frame
	var h=floors*3.08
	var f=Z*d*.5
	var style=rng.randi_range(0,6)
	var timber=style<=3 and not canal
	var brick=style==4 or canal and style<4
	var wall=tint(Color(pick(PLASTER)))
	var paint=Color(pick(SHUTTERS))
	var stone=tint(ROCK)
	var mat=LIME
	if brick:
		wall=tint(Color("b56c4c"))
		mat=BRICK
	elif style==6:
		wall=stone
		mat=ST
	var top=Color(pick(ROOFS))
	var end=rng.randf()<.44 or canal
	var bays=maxi(2,roundi(w/2.85))
	var step=w/bays
	var entry=rng.randi_range(0,bays-1)
	fence_rect(w,d)
	box(U*1.52,w,3.08,d,wall if brick else stone,BRICK if brick else ST)
	box(f+Z*.61+U*.053,w+.02,.10,1.32,ROCK,FLAG)
	box(f+Z*1.29+U*.075,w,.13,.145,ROCK,ST)
	var lip=.31 if timber else 0.0
	box(U*(h*.5+1.53)+Z*lip*.5,w,h-3.06,d+lip,wall,mat)
	for floor in range(1,floors+1):
		box(f+U*(floor*3.08-.055)+Z*lip,w+.1,.19,.23,WOOD if timber else stone,OAK if timber else ST)
	if timber:
		for j in bays+1:
			var p=f+X*(j*step-w*.5)+Z*(lip+.055)
			box(p+U*(h*.5+1.54),.17,h-3.08,.18,WOOD,OAK)
			beam(p-U*.31+U*2.85-Z*.33,p+U*3,.155,WOOD)
			if j<bays:
				for k in range(1,floors):
					var q=p+U*k*3.08
					beam(q+U*.83,q+X*.72,.12,WOOD)
					beam(q+X*step+U*.83,q+X*(step-.72),.12,WOOD)
	if end:
		var rise=w*randf2(.38,.56)
		frame=base.translated_local(Z*lip*.5)
		roof(w,d+lip,h,rise,top,wall,mat)
		if rise>2.2:window(Z*(d+lip)*.5+U*(h+1.06),paint,false)
	else:
		frame=base.translated_local(Z*lip*.5).rotated_local(U,PI/2)
		roof(d+lip,w,h,d*.46,top,wall,mat)
		frame=base
		for j in range(1,bays,2):
			frame=base.translated_local(Vector3(j*step-w*.5,h+.21,d*.5+lip-.92))
			box(Vector3(0,.76,-.83),1.57,1.52,1.72,wall,mat)
			window(U*.77+Z*.04,paint,false)
			frame=frame.translated_local(-Z*.81)
			roof(1.6,1.8,1.54,.8,top,wall,mat)
	frame=base
	var chimney=Vector3(w*.23,h+1.65,-d*.14)
	box(chimney,.72,4.4,.76,stone,ST)
	box(chimney+U*2.15,.91,.25,.94,stone,ST)
	for j in bays:
		var p=f+X*((j+.5)*step-w*.5)
		detail=true
		if j==entry:
			door(p,paint)
			if rng.randf()<.58:garden(p+Z*.38+X*1.03)
			var post=p+X*.99+U*2.76
			beam(post,post+Z*1.1,.065,IRON)
			box(post+Z*.89-U*.31,.24,.45,.24,Color("ffcc79"))
			for y in [-.56,-.07]:box(post+Z*.89+U*y,.34,.085,.34,IRON)
		else:window(p+U*1.57,paint,step>2.55)
		for k in range(1,floors):
			window(p+U*(k*3.08+1.52)+Z*lip,paint,step>2.67 and style%3!=0)
		detail=false
	# Both returns face lanes at block ends.
	for s in [-1,1]:
		frame=base.rotated_local(U,s*PI/2)
		detail=true
		for k in floors:
			for j in [-.22,.22]:
				window(Vector3(j*d,1.55+k*3.08,w*.5),paint,false)
		detail=false
	frame=base
	detail=true
	frame=base.rotated_local(U,PI)
	for k in floors:
		for j in bays:
			window(Vector3((j+.5)*step-w*.5,1.55+k*3.08,d*.5),paint,step>2.7)
	frame=base
	detail=false
	if rng.randf()<.36:
		detail=true
		var p=f-X*(w*.5-.25)+Z*.29
		for i in rng.randi_range(6,13):
			shrub(p+U*(i*.45)+X*randf2(-.28,.3),randf2(.42,.72),Color("506233"))
		detail=false

func tower(w,h,spire=false):
	var p=frame
	box(U*h*.5,w,h,w,ROCK,ST)
	fence_rect(w,w)
	box(U*(h-.6),w+.6,.42,w+.6,PALE,ST)
	for j in 4:
		frame=p.rotated_local(U,j*PI/2)
		var f=Z*(w*.5+.07)
		for k in range(4,int(h)-2,4):
			arch(f+U*k,.51,1.26,PALE,.18)
		for i in 6:
			var q=f+X*((i-2.5)*w/6.)
			box(q+U*(h-1),.35,.79,.55,PALE,ST)
			if not spire:box(q+U*(h+.34),w*.102,.89,.52,ROCK,ST)
		if spire:
			var e=Z*(w*.5+.45)+U*h
			quad(e-X*(w*.5+.45),e+X*(w*.5+.45),U*(h+w*1.49),null,Color("424657"),TILE)
			box(e+U*1.3-X*(w*.5+.16)-Z*.29,.22,3,.22,IRON)
	frame=p
	if spire:lathe(U*(h+w*1.49),.13,.025,1.66,6,Color("c49745"))
func hanging(p,col):
	beam(p-X*.68,p+X*.68,.086,IRON)
	var a=p+Z*.05
	quad(a-X*.56-U*2.8,a+X*.56-U*2.8,a+X*.56,a-X*.56,col)
	quad(a-X*.56-U*2.8,a+X*.56-U*2.8,a-U*3.43,null,col)
	for signum in [-1,1]:
		box(a+X*signum*.48-U*1.4+Z*.02,.044,2.79,.035,Color("e9c379"))
	var diamond=a-U*1.48+Z*.032
	quad(diamond-X*.33,diamond-U*.67,diamond+X*.33,diamond+U*.67,Color("f3cf83"))
func tracery(p):
	var gold=Color("d5b37b")
	for j in 3:
		for k in 9:
			var q=p+X*(j-1)*.554+U*(k*.63+.39)
			quad(q-X*.255,q-U*.296,q+X*.255,q+U*.296,Color(["514659","725453","415e70","8a6b50"][(j+k)%4]))
		if j!=1:box(p+X*(j-1)*.293+U*3.22,.073,6.49,.08,PALE,ST)
	for k in [1,4,7]:box(p+U*(k*.63+.7),1.76,.088,.112,PALE)
	for j in [-1,1]:
		for i in 9:
			var a=PI*i/9
			var b=PI*(i+1)/9
			var c=p+X*j*.42+U*5.89
			beam(c+(X*cos(a)+U*sin(a))*.44,c+(X*cos(b)+U*sin(b))*.44,.066,gold,ST)
func clock_face(p):
	for j in 24:
		var a=radial(TAU*j/24)
		var b=radial(TAU*(j+1)/24)
		a=Vector3(a.x,a.z,0)
		b=Vector3(b.x,b.z,0)
		quad(p,p+a*1.69,p+b*1.69,null,Color("253440"))
		beam(p+a*1.68,p+b*1.68,.14,PALE,ST)
		if j%2==0:beam(p+a*1.18+Z*.07,p+a*1.52+Z*.07,.089,PALE,ST)
	beam(p+Z*.09,p+Vector3(-.64,.47,.09),.135,PALE,ST)
	beam(p+Z*.11,p+Vector3(.46,1.16,.11),.085,PALE,ST)

func outskirts():
	# Separate stream so rural details do not shift the street plan.
	rng.seed=623
	for i in 8:
		var a=road_angle(i,110)
		var b=road_angle(i+1,110)+(TAU if i==7 else 0.)
		place(Vector3.ZERO,a)
		drive(Z*139,Z*380,6.,ROAD,.035)
		for k in 3:
			var t=lerpf(a,b,.18+.32*k)
			place(radial(t)*129.85,t)
			tree(Vector3.ZERO,randf2(2.4,4.2))
			fence_rect(.58,.58)
			place(radial(t)*107.5,t)
			tree(Vector3.ZERO,randf2(1.9,3.3))
			fence_rect(.58,.58)
		for k in 28:
			var t=lerpf(a,b,randf2(.08,.92))
			place(radial(t)*randf2(170,285),t)
			tree(Vector3.ZERO,randf2(3.,6.))
		flush()

func cathedral():
	place(Vector3(0,0,-14),0)
	box(U*6,15,12,16,ROCK,ST)
	fence_rect(15,16)
	roof(15.,16.,12.,6.,Color("61585a"),ROCK,ST)
	for side in [-1,1]:
		for i in 5:
			var a=Vector3(side*7.55,0,i*3.25-6.5)
			box(a+U*5,.98,10,.72,PALE,ST)
			if i<4:
				var old=frame
				frame=frame.translated_local(a+Z*1.62).rotated_local(U*1.,side*PI/2)
				arch(U*2.3,.93,6.6,PALE,.38)
				frame=old
		box(Vector3(side*6.96,6,8),1.,12.,1.32,PALE,ST)
		lathe(Vector3(side*6.96,12,8),.71,.0,3,6,ROCK)
		arch(Vector3(side*4.66,2.,8.1),.91,6.,PALE,.42)
	arch(Z*8.26,2.19,3.8,PALE,.67)
	box(Z*8.38+U*1.9,4.26,3.8,.19,WOOD,OAK)
	box(Z*8.49+U*1.9,.11,3.8,.16,IRON)
	for j in [-1,1]:
		for y in [1.1,2.9]:box(Vector3(j*1.31,y,8.51),1.56,.145,.11,IRON)
		box(Vector3(j*.28,1.82,8.56),.13,.32,.14,PALE)
		for k in 4:box(Vector3(j*(.39+k*.47),2.,8.48),.026,3.5,.058,IRON)
	for side in [-1,1]:
		tracery(Vector3(side*4.66,2.,8.23))
		hanging(Vector3(side*3.0,9.75,8.4),Color("813332"))
	var rose=Z*8.23+U*9.62
	for i in 20:
		var a=X*cos(i*TAU/20)+U*sin(i*TAU/20)
		var b=X*cos((i+1)*TAU/20)+U*sin((i+1)*TAU/20)
		quad(rose,rose+a*2.26,rose+b*2.26,null,Color(["304457","7c564b","3b5267","513644"][i%4]))
		beam(rose+a*1.49,rose+b*1.49,.073,PALE,ST)
		beam(rose+a*.63,rose+b*.63,.08,PALE,ST)
		beam(rose+a*2.26,rose+b*2.26,.25,PALE,ST)
		beam(rose,rose+a*2.26,.09,PALE,ST)
	for i in 3:box(Vector3(0,.085+i*.15,9),7.-i*.35,.17,2.65-i*.6,ROCK,FLAG)
	place(Vector3(11.5,0,-11),0)
	tower(7.2,26.,true)
	clock_face(Vector3(0,20.7,3.98))
	flush()
func road_angle(i,r):
	i=i%8
	return spokes[i]+(.062+.024*cos(i*4))*sin(r*.052+i*2.3)
func point(i,r):
	return radial(road_angle(i,r))*r
func drive(a,b,w,mat=FLAG,y=.018):
	var side=(b-a).normalized().cross(U)*w*.5
	var v=U*y
	quad(a+side+v,b+side+v,b-side+v,a-side+v,Color("c7b69e"),mat)
func garden_square():
	place(Vector3(-5,0,7),0)
	lathe(Vector3.ZERO,2.53,2.53,.65,16,ROCK,ST)
	lathe(U*.63,2.34,2.34,.06,16,Color("478888"))
	lathe(U*.68,.54,.29,1.53,10,PALE,ST)
	lathe(U*1.9,.36,1.23,.38,14,PALE)
	lathe(U*2.28,.27,.04,.87,8,PALE)
	for i in 16:block(radial(i*TAU/16)*2.5,radial((i+1)*TAU/16)*2.5)
	for i in 6:
		place(Vector3((-1 if i<3 else 1)*16,0,2+(i%3)*5.2),PI*.5 if i<3 else -PI*.5)
		fence_rect(3.75,2.36)
		for x in [-1.75,1.75]:
			for z in [-1.,1.]:box(Vector3(x,1.2,z),.094,2.4,.094,WOOD,OAK)
		box(U*.56,3.65,1.08,1.92,WOOD,OAK)
		for j in 12:
			var c=PALE if j%2 else [Color("99412c"),Color("355b63"),Color("ba8027")][i%3]
			for side in [-1.,1.]:
				var p=U*2.99+X*(j-6)*.34
				var q=p+Z*side*1.36-U*.66
				quad(p,p+X*.341,q+X*.341,q,c)
				quad(q,q+X*.341,q+X*.341-U*.245,q-U*.245,c)
			for k in 4:
				lathe(Vector3((j-5.5)*.27,1.07,k*.38-.6),.15,.08,randf2(.2,.43),6,pick([Color("ab372a"),Color("b9ad50"),Color("e59936")]))
	for p in [Vector3(-11,0,-5),Vector3(12,0,15),Vector3(-14,0,14),Vector3(19,0,-5)]:
		place(p,0);tree(Vector3.ZERO,2.85);fence_rect(.53,.53)
	flush()

func districts():
	for ring in 5:
		for i in 8:
			var radius=[32.,48.,64.,80.,97.][ring]+sin(i*3.7+ring*.56)*2.1
			var a=road_angle(i,radius)
			var b=road_angle(i+1,radius)+(TAU if i==7 else 0.)
			var margin=[3.6,3.4,3.8,4.1,4.1][ring]
			var n=maxi(1,roundi(((b-a)*radius-2*margin)/7.85))
			var step=(b-a-2*margin/radius)/n
			for j in n:
				var t=a+margin/radius+step*(j+.5)
				var gap=2.2 if j==n/2 and n>4 else .22
				var w=maxf(4.6,2*tan(step*.5)*(radius-5.6)-gap)
				var depth=randf2(9.2,11.8)
				var offset=sin(3*t+ring)*1.55+sin(7*t)*.6+randf2(-.49,.49)
				var outward=ring==4 or ring==2 and i%3==1
				var pos=radial(t)*(radius+offset)
				place(pos,t+(0 if outward else PI))
				var h=rng.randi_range(2,3)
				if i==2 and ring==1 and j==n/2:
					tower(w,19)
				else:
					house(w,depth,h,ring==4)
				if j%4==1:
					place(pos+radial(t)*(-7.3 if outward else 7.3),0)
					tree(Vector3.ZERO,randf2(1.7,2.9))
					fence_rect(.55,.55)
			flush()
func canal_r(t):
	return 110.+sin(3*t)*1.35+cos(7*t)*.76
func waterway():
	frame=Transform3D.IDENTITY
	for i in 192:
		var a=i*TAU/192
		var b=(i+1)*TAU/192
		var p=radial(a)*canal_r(a)
		var q=radial(b)*canal_r(b)
		var r=radial(a)*127
		var s=radial(b)*127
		var v=U*1.55
		quad(radial(a)*151,radial(a)*780,radial(b)*780,radial(b)*151,Color("85964f"),FIELD)
		quad(Vector3.ZERO,p,q,null,Color("b3a68e"),ROAD)
		quad(r,radial(a)*151,radial(b)*151,s,Color("ac9e87"),ROAD)
		quad(p-v,r-v,s-v,q-v,Color.WHITE,WATER)
		quad(p-U*3,q-U*3,q,p,ROCK,ST)
		quad(s-U*3,r-U*3,r,s,ROCK,ST)
		drive(p-radial(a)*1.22,q-radial(b)*1.22,2.4)
		drive(r+radial(a)*1.15,s+radial(b)*1.15,2.25)
		for pair in [[p,q],[r,s]]:
			var start=pair[0]
			var stop=pair[1]
			var inside=false
			for j in 8:
				var f=radial(road_angle(j,110))
				if f.dot(start)>0:
					var tangent=f.cross(U)
					var l=tangent.dot(start)
					var h=tangent.dot(stop)
					if minf(l,h)<4.45 and maxf(l,h)>-4.45:
						inside=true
						for signum in [-1,1]:
							if signum*l>4.45:block(start,start.lerp(stop,(signum*4.45-l)/(h-l)))
							if signum*h>4.45:block(stop,start.lerp(stop,(signum*4.45-l)/(h-l)))
			if not inside:
				block(start,stop)
				beam(start+U*.18,stop+U*.18,.39,ROCK,ST)
		if i%3==0:
			place(radial(a)*randf2(154,198),a)
			tree(Vector3.ZERO,3.5)
			frame=Transform3D.IDENTITY
	
	for i in 32:
		var p=radial(TAU*i/32)*450
		lathe(p-U*80,215,22,randf2(106,164),9,Color("526749"),FIELD)
	flush()
func gate():
	var prev=frame
	for signum in [-1,1]:
		frame=prev.translated_local(X*signum*6.55)
		tower(5.8,15.,true)
	frame=prev
	box(U*10.55,8.,5.15,5.,ROCK,ST)
	for i in 6:box(Vector3(i*1.32-3.3,13.6,0),.75,1.13,5,ROCK,ST)
	for side in [0,PI]:
		frame=prev.rotated_local(U,side)
		arch(Z*2.52,3.25,4.6,PALE,.54,false)
		arch(Z*2.55+U*9.22,.65,1.69,PALE,.32)
		for s in [-1,1]:hanging(Vector3(s*4.94,11.5,3.12),Color("973331"))
		for j in 24:
			var x=j*6.5/24-3.25
			var y=4.61+sqrt(maxf(0,10.5625-(x+.135)*(x+.135)))
			box(Vector3(x+.135,(8.1+y)*.5,0),.275,8.1-y,5.,ROCK,ST)
	frame=prev
func walls():
	for i in 8:
		var a=road_angle(i,110.)
		var b=road_angle(i+1,110.)+(TAU if i==7 else 0.)
		place(radial(a)*138,a)
		gate()
		place(radial(a)*118,a)
		box(-U*.36,9.5,.75,23.,ROCK,ROAD)
		for s in [-1,1]:
			var x=X*s*4.58
			box(x+U*.44,.53,.96,21,ROCK,ST)
			box(x+U*.94,.63,.16,21,PALE,FLAG)
			block(x-Z*10.5,x+Z*10.5)
			for k in [-7,0,7]:
				var p=x+Z*k
				box(p+U*.85,.98,1.74,.98,ROCK,ST)
				box(p+U*1.72,1.12,.18,1.12,PALE,ST)
				lathe(p+U*1.8,.32,.17,1.25,8,ROCK)
				lathe(p+U*3.05,.29,.01,.56,8,ROCK)
			var prev=frame
			frame=prev.translated_local(x-U*2.6).rotated_local(U,PI/2*s)
			for j in [-7,0,7]:
				for k in 18:
					var u=j-3.5+(k+.5)*7/18
					var h=2.-1.86*pow((u-j)/3.5,2)
					box(Vector3(u,(2.34+h)/2,0),.396,2.34-h,.6,ROCK,ST)
			frame=prev
		for j in 10:
			var t=lerpf(a,b,(j+.5)/10)
			var w=276*tan((b-a)/20)
			place(radial(t)*138,t)
			if j==0 or j==9:
				var dir=1 if j==0 else -1
				var extra=w-8.6
				if extra>0:
					box(Vector3(dir*4.3,3.55,0),extra+.4,7.1,2.1,ROCK,ST)
					block(X*dir*(4.3-extra*.55),X*dir*w*.51)
				continue
			box(U*3.55,w+.22,7.1,2.1,ROCK,ST)
			box(U*6.9,w+.25,.46,2.43,PALE,ST)
			block(-X*w*.51,X*w*.51)
			for k in 6:box(Vector3((k-2.5)*w/6,7.55,0),w*.09,1.,1.85,ROCK,ST)
			if j in [3,7]:tower(5.,10.)
		flush()
func reflect_water():
	reflection.size=Vector2i(768,480)
	reflection.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(reflection)
	reflected.cull_mask=1
	reflected.far=560
	reflected.environment=cam.environment
	reflection.add_child(reflected)
	reflected.make_current()
	materials[WATER].set_shader_parameter("mirror",reflection.get_texture())
func lighting():
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-43,-63,0)
	sun.light_color=Color("ffe0b1")
	sun.light_energy=1.23
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=225
	sun.shadow_normal_bias=.62
	add_child(sun)
	var env=Environment.new()
	var sky=Sky.new()
	var atm=ProceduralSkyMaterial.new()
	atm.sky_top_color=Color("386da8")
	atm.sky_curve=.16
	atm.sky_horizon_color=Color("fff0d6")
	atm.ground_horizon_color=Color("decdaa")
	atm.ground_bottom_color=Color("8e7866")
	sky.sky_material=atm
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c3d3ef")
	env.ambient_light_energy=.51
	env.fog_enabled=true
	env.fog_density=.0027
	env.fog_light_color=Color("d2c8ae")
	env.fog_sky_affect=.23
	env.ssao_enabled=true
	env.ssao_radius=1.9
	env.ssao_intensity=3.4
	env.ssr_enabled=false
	env.ssr_max_steps=120
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.02
	cam.environment=env
	cam.far=920
	add_child(cam)
	cam.make_current()
	reflect_water()
	old_aa=get_viewport().msaa_3d
	get_viewport().msaa_3d=Viewport.MSAA_2X
func start_view(i):
	view_id=i
	var spot=views[i]
	player.position=spot[1]+U*.91
	yaw=spot[2]
	pitch=spot[3]
	overhead=i==views.size()-1
	focus=Vector3.ZERO
func _ready():
	var then=Time.get_ticks_msec()
	rng.seed=seed_id
	textures()
	for i in 8:spokes.append(i*PI/4+randf2(-.097,.097))
	waterway()
	walls()
	cathedral()
	garden_square()
	districts()
	outskirts()
	var shell=StaticBody3D.new()
	add_child(shell)
	var solid=ConcavePolygonShape3D.new()
	solid.backface_collision=true
	solid.set_faces(faces)
	var hit=CollisionShape3D.new()
	hit.shape=solid
	shell.add_child(hit)
	var cap=CapsuleShape3D.new()
	cap.radius=.35
	cap.height=1.8
	var body=CollisionShape3D.new()
	body.shape=cap
	player.add_child(body)
	player.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	add_child(player)
	lighting()
	var a=road_angle(0,110)
	views=[["Minster Square",Z*22-X*2,-.13,.32],["Weavers' Lane",radial(road_angle(0,48.))*42,road_angle(0,48.)+1.36,.12],["East Quay",radial(a)*129,a-.94,-.08],["Bridge",radial(a)*111,a+PI,.19],["Town",Z*20,.43,0.]]
	start_view(0)
	var ui=CanvasLayer.new()
	add_child(ui)
	ui.add_child(hud)
	hud.position=Vector2(18,15)
	hud.add_theme_constant_override("outline_size",5)
	print("Bellwick houses=",homes," triangles=",triangles," generation ms=",Time.get_ticks_msec()-then)
	if "--bellwick-check" in OS.get_cmdline_user_args():check()
func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			get_viewport().msaa_3d=old_aa
			finished.emit()
		if e.keycode==KEY_TAB:
			overhead=!overhead
			focus=player.position
		if e.keycode>=KEY_1 and e.keycode<=KEY_5:start_view(e.keycode-KEY_1)
		if e.keycode==KEY_H:hud.visible=!hud.visible
	if e is InputEventMouseButton:
		if e.button_index in [1,2]:drag=e.pressed
		if overhead and e.pressed and e.button_index in [4,5]:span=clamp(span*(.85 if e.button_index==4 else 1.18),35,540)
	if e is InputEventMouseMotion and drag:
		if overhead:focus-=Vector3(e.relative.x,0,e.relative.y).rotated(U,yaw)*span/get_viewport().size.y
		else:
			yaw-=e.relative.x*.004
			pitch=clamp(pitch-e.relative.y*.004,-1.45,1.45)
func _physics_process(dt):
	var dir=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).normalized().rotated(U,yaw)
	cam.environment.fog_density=.0 if overhead else .00105
	if overhead:
		focus+=dir*span*dt*.48
		cam.set_orthogonal(span,.15,1350)
		cam.rotation=Vector3(-.86,yaw,0)
		cam.position=focus+cam.basis.z*460
	else:
		player.velocity=dir*(10. if Input.is_key_pressed(KEY_SHIFT) else 4.1)
		player.move_and_slide()
		player.position.y=.91
		if player.position.length()>248:player.position=player.position.normalized()*248
		cam.set_perspective(67,.09,920)
		cam.rotation=Vector3(pitch,yaw,0)
		cam.position=player.position+U*.76
	var dry=overhead or player.position.length()<62 or player.position.length()>158
	materials[WATER].set_shader_parameter("aerial",dry)
	if not dry:
		reflection.size=Vector2i(720,roundi(720.*get_viewport().size.y/get_viewport().size.x))
		reflection.render_target_update_mode=SubViewport.UPDATE_ONCE
		reflected.position=Vector3(cam.position.x,-3.1-cam.position.y,cam.position.z)
		reflected.rotation=Vector3(-pitch,yaw,0)
		reflected.fov=cam.fov
	hud.text="BELLWICK    •    1  Minster     2  Lane     3  Quay     4  Bridge     5  City      /      WASD   Drag   Tab   H   Esc"
func check():
	hud.hide()
	for i in views.size():
		start_view(i)
		for j in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pic=get_viewport().get_texture().get_image()
		pic.save_png(OS.get_environment("AP_CAPTURE")+"/bellwick"+str(i)+".png")
		print("view ",i," spawn clear=",not player.test_move(player.global_transform,Vector3(.035,0,0))," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for i in [0,3]:
		overhead=false
		var t=road_angle(i,48.)
		player.position=radial(t)*42+U*.91
		yaw=t+1.36
		pitch=.12
		for j in 4:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pic=get_viewport().get_texture().get_image()
		pic.save_png(OS.get_environment("AP_CAPTURE")+"/lane"+str(i)+".png")
	for i in 8:
		var blocked=[]
		for j in range(24,147,2):
			var a=point(i,mini(j,110)) if j<=110 else radial(road_angle(i,110))*j
			var b=point(i,j+2) if j<110 else radial(road_angle(i,110))*(j+2)
			var info=KinematicCollision3D.new()
			if player.test_move(Transform3D(Basis(),a+U*.91),b-a,info):
				blocked.append(j)
				if i==0: print("impact ",info.get_position()," normal ",info.get_normal()," a ",a)
		print("route ",i," blocked ",blocked)
	var gaps=[]
	for i in 720:
		var ray=radial(i*TAU/720)
		var door_ray=false
		for j in 8:
			if (ray-radial(road_angle(j,110))).length()*138<3.68:door_ray=true
		if not door_ray and not player.test_move(Transform3D(Basis(),ray*132+U*.91),ray*11):gaps.append(i)
	print("Fortifications gaps ",gaps)
	var press=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	var motion=InputEventMouseMotion.new()
	motion.relative=Vector2(20,12)
	var before=yaw
	get_viewport().push_input(press)
	get_viewport().push_input(motion)
	var after=yaw
	press.pressed=false
	get_viewport().push_input(press)
	get_viewport().push_input(motion)
	print("drag turns and releases ",before!=after and after==yaw)
	get_tree().quit()

