extends "res://storm_houses.gd"
func course(a,b,c,d,col,uv):
	var begin=street_mesh.pos.size()
	street_mesh.put(a,b,c,d,col,3.5)
	for i in 4:street_mesh.uv[begin+i]=uv[i]*Vector2(.22,.244)
# The offline polygon union supplies one continuous surface per material.
# Keep the threshold below the sill and the channel below the raised kerb.
func paving_layer(tris,h,color,mat):
	for t in tris:
		var a=Vector3(t[0],h,t[1])
		var b=Vector3(t[2],h,t[3])
		var c=Vector3(t[4],h,t[5])
		if (b-a).cross(c-a).y<0:quad(a,c,b,null,color,mat)
		else:quad(a,b,c,null,color,mat)

func fascia(lines,low,high,col):
	for coords in lines:
		for j in range(2,coords.size(),2):
			var a=Vector3(coords[j-2],low,coords[j-1])
			var b=Vector3(coords[j],low,coords[j+1])
			if a.distance_squared_to(b)<.000001:continue
			quad(a,b,b+U*(high-low),a+U*(high-low),col,ST)

func avenue(path,width):
	var joints=[]
	var run=0.
	for i in path.size():
		var back=(path[i]-path[maxi(i-1,0)]).normalized()
		var ahead=(path[mini(i+1,path.size()-1)]-path[i]).normalized()
		if i==0:back=ahead
		if i==path.size()-1:ahead=back
		var side=(back+ahead).normalized().cross(U)
		joints.append(side/maxf(.5,side.dot(ahead.cross(U))))
	for i in range(1,path.size()):
		var a=path[i-1]
		var b=path[i]
		var len=a.distance_to(b)
		# Ease the wheel ruts into a single flat cobbled intersection.
		var left=4.1 if junctions[a]>2 else 0.
		var right=4.1 if junctions[b]>2 else 0.
		var cuts=[Vector2(left,0. if left else 1.)]
		if left:cuts.append(Vector2(left+2.,1.))
		if right:cuts.append(Vector2(len-right-2.,1.))
		cuts.append(Vector2(len-right,0. if right else 1.))
		var track=[0.,.32,.49,.71,1.-.13/width]
		var rise=[.049,.027,.023,.016,.006]
		var shades=["c6b396","bba586","94826b","b6a287","91816d"]
		for j in range(1,cuts.size()):
			var u=cuts[j-1]
			var v=cuts[j]
			var start=a.lerp(b,u.x/len)
			var end=a.lerp(b,v.x/len)
			var s1=joints[i-1].lerp(joints[i],u.x/len)
			var s2=joints[i-1].lerp(joints[i],v.x/len)
			for side in [-1.,1.]:
				for k in range(1,track.size()):
					var x=track[k-1]*width*side
					var y=track[k]*width*side
					var p=start+s1*x+U*(.014+rise[k-1]*u.y)
					var q=end+s2*x+U*(.014+rise[k-1]*v.y)
					var r=end+s2*y+U*(.014+rise[k]*v.y)
					var s=start+s1*y+U*(.014+rise[k]*u.y)
					var uv=[Vector2(x,run+u.x),Vector2(x,run+v.x),Vector2(y,run+v.x),Vector2(y,run+u.x)]
					if side<0:course(p,q,r,s,Color(shades[k]),uv)
					else:course(s,r,q,p,Color(shades[k]),[uv[3],uv[2],uv[1],uv[0]])
		run+=len

func roads(data):
	var paving=JSON.parse_string(FileAccess.get_file_as_string("res://storm_streets.json"))
	tree_sites=paving.trees
	paving_layer(paving.center,.014,Color("a7947c"),ROAD)
	paving_layer(paving.gutter,.021,Color("706658"),ROAD)
	paving_layer(paving.paving,.103,Color("cdbda3"),FLAG)
	fascia(paving.borders,-.05,.103,Color("918675"))
	paving_layer(paving.curb,.116,Color("e2cfaf"),FLAG)
	fascia(paving.edges,.103,.116,ROCK)
	flush()
	for road in data.roads.geometries:
		var path=ring(road.coordinates)
		paths.append(path)
		for i in path.size():
			var k=path[i]
			junctions[k]=junctions.get(k,0)+(1 if i==0 or i==path.size()-1 else 2)
	for i in paths.size():
		avenue(paths[i],data.roads.geometries[i].width*SCALE*.5)
	for entry in paving.links:
		var continuation=[]
		for p in entry:continuation.append(vec(p))
		paths.append(continuation)
	var cobbles=MeshInstance3D.new()
	cobbles.mesh=ArrayMesh.new()
	street_mesh.commit(cobbles.mesh,materials[ROAD])
	add_child(cobbles)

const TIDE=-1.08
var piers=[]

func quay_section(a,b):
	if a.distance_to(b)<.01:return
	block(a,b)
	var count=ceili(a.distance_to(b)/1.18)
	for i in count:
		var p=a.lerp(b,float(i)/count)
		var q=a.lerp(b,(i+.99)/count)
		beam(p-U*.045,q-U*.045,.31,tint(PALE),ST)

func hawser(a,b,sag):
	var prev=a
	for j in range(1,11):
		var t=j*.1
		var next=a.lerp(b,t)-U*(sag*4*t*(1.-t))
		beam(prev,next,.038,Color("b19161"))
		prev=next

func pier(origin,along,width):
	var length=along.length()
	place(origin,atan2(along.x,along.z))
	piers.append([frame,length,width])
	var oak=Color("936744")
	var tar=Color("50372b")
	var half=width*.5
	# Deck boards bridge the gap between the quay coping and the first bearer.
	var count=ceili((length+.18)/.238)
	var step=(length+.18)/count
	for i in count:
		var z=-.18+(i+.5)*step
		box(Vector3(0,.049+randf2(-.003,.003),z),width+randf2(-.022,.026),.116,step-.007,tint(oak),OAK)
		# Grain follows the long axis of the upper face.
		var batch=surfaces[OAK]
		for k in range(batch.uv.size()-8,batch.uv.size()-4):
			var uv=batch.uv[k]
			batch.uv[k]=Vector2(uv.y+i*.117,uv.x+i*.221)
		for side in [-1.,1.]:
			lathe(Vector3(side*(half-.245),.108,z),.014,.014,.004,6,IRON,FLAT)
	var bays=ceili(length/3.25)
	for side in [-1.,1.]:
		var x=side*(half-.12)
		box(Vector3(x,-.139,length*.5),.24,.29,length,tar,OAK)
		box(Vector3(x,.154,length*.5),.105,.115,length,tint(oak),OAK)
		block(X*x,X*x+Z*length)
		var prev
		for j in range(bays+1):
			var p=Vector3(x,0,lerpf(.2,length-.17,float(j)/bays))
			var top=randf2(.76,.88)
			lathe(p-U*1.85,.169,.143,top+1.85,12,tint(tar),OAK)
			lathe(p+U*(TIDE-.22),.174,.167,.39,12,Color("363d30"),OAK)
			for h in [.28,top-.14]:lathe(p+U*h,.154,.154,.056,12,IRON,FLAT)
			lathe(p+U*top,.146,.132,.026,12,Color("bc9264"),OAK)
			if j>0:
				var reach=Z*1.06
				beam(p-U*.91,p-reach-U*.21,.13,tar)
				beam(prev-U*.91,prev+reach-U*.21,.13,tar)
				if j!=bays or side<0:hawser(prev+U*.65,p+U*.65,.235)
			if side>0:box(p-X*x-U*.39,width+.14,.2,.215,tar,OAK)
			prev=p
	block(Vector3(-half,0,length),Vector3(half,0,length))
	# Hand-wound coil by the mooring post, clear of the walking line.
	for j in 5:
		var center=Vector3(half-.57,.134+j*.01,length-.76)
		var r=.245-.024*j
		for i in 18:
			beam(center+radial(i*TAU/18)*r,center+radial((i+1)*TAU/18)*r,.031,Color("b89762"))
	frame=Transform3D.IDENTITY

func harbor(data):
	quay=ring(data.water.coordinates[0][0])
	plane(quay,TIDE,Color.WHITE,WATER)
	var water=materials[WATER]
	water.shader=preload("res://storm_water.gdshader")
	water.set_shader_parameter("ripple",water_ripple)
	var anchors=PackedVector4Array()
	var coast=PackedVector4Array()
	var land=ring(data.earth.coordinates[0])
	for i in quay.size():
		var a=quay[i-1]
		var b=quay[i]
		var length=a.distance_to(b)
		var tangent=(b-a)/length
		var gaps=[]
		# Only the architectural waterfront needs a masonry wall and coping.
		if rim.has(a) and rim.has(b):
			coast.append(Vector4(a.x,a.z,b.x,b.z))
			quad(a-U*2.,b-U*2.,b,a,ROCK,ST)
			beam(a+U*TIDE,b+U*TIDE,.23,Color("56543c"),ST)
		# Keep a separate cargo berth between the two market fishing piers.
		if minf(a.z,b.z)<4.55 and maxf(a.z,b.z)>4.55 and maxf(a.x,b.x)<30.:
			var foot=a.lerp(b,inverse_lerp(a.z,b.z,4.55))
			var along=Vector3(34.-foot.x,0.,-.55)
			gaps.append([(foot-a).dot(tangent),1.3])
			pier(foot,along,2.6)
			anchors.append(Vector4(foot.x,foot.z,34.,4.))
		for dock in data.planks.geometries:
			var ends=ring(dock.coordinates)
			var t=(ends[0]-a).dot(tangent)
			var foot=a+tangent*t
			if t<0 or t>length or foot.distance_to(ends[0])>.03:continue
			var width=dock.width*SCALE
			gaps.append([t,width*.5])
			pier(foot,ends[1]-foot,width)
			anchors.append(Vector4(foot.x,foot.z,ends[1].x,ends[1].z))
		gaps.sort_custom(func(x,y):return x[0]<y[0])
		var start=a
		for g in gaps:
			quay_section(start,a+tangent*(g[0]-g[1]))
			start=a+tangent*(g[0]+g[1])
		if rim.has(a) and rim.has(b):quay_section(start,b)
		elif land.has(a) and land.has(b):
			block(a,b)
			quad(a-U*1.5,b-U*1.5,b,a,Color("796851"),ST)
	water.set_shader_parameter("quays",coast)
	water.set_shader_parameter("docks",anchors)
	water.set_shader_parameter("quay_count",coast.size())
	water.set_shader_parameter("dock_count",anchors.size())

func surroundings(data):
	plane(ring(data.earth.coordinates[0]),-.04,Color("91a15d"),FIELD)
	rim=ring(data.walls.geometries[0].coordinates[0])
	
	square=ring(data.squares.coordinates[0][0])
	harbor(data)
	for pair in settlement.walls:
		var a=vec(pair[0])
		var b=vec(pair[1])
		var t=(b-a).normalized()
		var w=a.distance_to(b)
		place((a+b)/2,atan2(-t.z,t.x))
		box(U*3.12,w+.1,6.25,2.1,ROCK,ST)
		box(U*6.23,w+.14,.23,2.34,PALE,ST)
		fence_rect(w,2.1)
		var n=ceili(w/1.65)
		for j in n:box(Vector3(w*((j+.5)/n-.5),6.68,0),.83,.76,2.,ROCK,ST)
		frame=Transform3D.IDENTITY
	flush()
	roads(data)

# Each branch carries a solid, lobed crown with smaller folded leaves around
# its surface. Shared meshes keep the leaf detail local to the camera.
var tree_sites=[]
var canopies={}
var woods={}
var tree_colors=[Color("5f8138"),Color("7b9138"),Color("678445"),Color("8c9a40")]

func lobe(v,phase):
	var scale_r=1.+.14*sin(5.*v.x+phase+2.*v.z)*cos(4.*v.y+phase)+.09*sin(8.*v.z-4.*v.y+phase)
	return v*Vector3(1.,.87,.94)*scale_r

func leaf_face(batch,a,b,c,color):
	batch.put(a,b,c,null,color.srgb_to_linear(),1.)

func foliage_mesh(index):
	var phase=index*2.39996
	var color=tree_colors[index%4]
	var core=Batch.new()
	var tips=Batch.new()
	var rings=[]
	for row in 8:
		var points=[]
		var angle=-PI*.5+row*PI/7
		for i in 12:
			var v=radial(phase+i*TAU/12+row*.23)*cos(angle)+U*sin(angle)
			points.append(lobe(v,phase))
		rings.append(points)
	for row in 7:
		for i in 12:
			var a=rings[row][i]
			var b=rings[row][i-1]
			var c=rings[row+1][i-1]
			var d=rings[row+1][i]
			var base=color*(.53+.052*row)
			var start=core.pos.size()
			if row>0:leaf_face(core,a,c,b,base)
			if row<6:leaf_face(core,a,d,c,base)
			for n in range(start,core.pos.size()):
				core.normal[n]=(core.pos[n].normalized()+core.normal[n]*.31).normalized()
	for i in 250:
		var y=1.-2.*(i+.5)/250
		var normal=U*y+radial(phase+2.39996*i)*sqrt(1.-y*y)
		var branch=lobe(normal,phase)*randf2(.83,1.01)
		var axis=normal.cross(U).normalized()
		for side in [-1.,1.]:
			var f=(normal+.59*axis*side+U*randf2(-.6,.5)).normalized()
			var wing=f.cross(axis).rotated(f,randf2(-1.3,1.3)).normalized()
			var length=randf2(.13,.264)
			var tip=branch+length*f-U*.062
			var vein=branch.lerp(tip,.46)+U*.021
			var t=color*randf2(.78,1.18)*(.94+.18*y)
			for signum in [-1.,1.]:
				var edge=vein+wing*length*.33*signum-U*.023
				leaf_face(tips,branch,edge,tip,t)
				for k in range(-3,0):
					tips.normal[k]=(normal+U*.48+wing*.34*signum).normalized()
	var meshes=[]
	for batch in [core,tips]:
		var mesh=ArrayMesh.new()
		batch.commit(mesh,materials[FLAT])
		meshes.append(mesh)
	canopies[index]=meshes

func crown(center,r,palette):
	var index=palette+4*(absi(roundi(frame.origin.x))%3)
	var pose=frame*Transform3D(Basis(U,randf2(0.,TAU)).scaled(Vector3(r,r*randf2(.76,1.23),r)),center)
	var cell=Vector3i(floori(pose.origin.x/38.),index,floori(pose.origin.z/38.))
	if not woods.has(cell):woods[cell]=[]
	woods[cell].append(pose)

func plant_canopies():
	for index in 12:foliage_mesh(index)
	for cell in woods:
		for layer in 2:
			var batch=MultiMesh.new()
			batch.transform_format=MultiMesh.TRANSFORM_3D
			batch.mesh=canopies[cell.y][layer]
			batch.instance_count=woods[cell].size()
			for i in batch.instance_count:batch.set_instance_transform(i,woods[cell][i])
			var stand=MultiMeshInstance3D.new()
			stand.multimesh=batch
			if layer==1:
				stand.visibility_range_end=95.
				stand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(stand)
	woods.clear()

func planting_bed(p):
	# The street mesh has a matching 24-sided hole. Keep a visible earth ring
	# around the roots and a separate narrow curb beyond it.
	frame=Transform3D(Basis.IDENTITY,p)
	lathe(-U*.08,1.09,1.09,.16,24,Color("67452c"),LIME)
	for i in 24:
		var a=radial(i*TAU/24)
		var b=radial((i+1)*TAU/24)
		if Geometry2D.is_point_in_polygon(v2(p),polygon(rim)):
			var v=U*.155
			quad(a*.965+v,b*.965+v,b*1.125+v,a*1.125+v,tint(ROCK),ST)
			quad(b*.965,a*.965,a*.965+v,b*.965+v,ROCK,ST)
			quad(a*1.125,b*1.125,b*1.125+v,a*1.125+v,ROCK,ST)
		for j in 3:
			var root=a*randf2(.59,.89)+U*.074
			var across=a.cross(U)*.034
			quad(root-across,root+across,root+a*.079+U*randf2(.12,.27),null,tint(Color("7a903b")))
func bough(a,b,ra,rb):
	var along=(b-a).normalized()
	var right=along.cross(X).normalized()
	var forward=right.cross(along)
	for i in 7:
		var v=right*cos(TAU*i/7)+forward*sin(TAU*i/7)
		var w=right*cos(TAU*(i+1)/7)+forward*sin(TAU*(i+1)/7)
		quad(a+v*ra,a+w*ra,b+w*rb,b+v*rb,WOOD,OAK)
func broadleaf(p,size):
	planting_bed(p)
	place(p,randf2(0.,TAU))
	var palette=rng.randi_range(0,3)
	var habit=randf2(.76,1.13)
	var elbow=Vector3(randf2(-.28,.28),randf2(3.28,3.81),0)
	var top=elbow+U*size*(1.96-habit)+Z*.21
	bough(U*.05,U*.71,.415,.266)
	bough(U*.71,elbow,.266,.181)
	bough(elbow,top,.181,.077)
	for i in 6:
		var axis=radial(i*TAU/6.+randf2(-.19,.19))
		bough(axis*.14+U*.36,axis*randf2(.54,.76)+U*.048,.138,.044)
	fence_rect(.55,.55)
	for j in 8:
		var axis=radial(j*2.39996)
		var root=elbow.lerp(top,float(j)/8.)
		var knee=root+axis*size*randf2(.27,.56)*habit+U*.66
		bough(root,knee,.104,.065)
		for k in [-1,1]:
			var tip=knee+axis.rotated(U,k*.69)*size*.31*habit+U*randf2(.52,1.42)
			bough(knee,tip,.067,.021)
			crown(tip,size*randf2(.33,.53),palette)
	crown(top+U*1.5,size*.54,palette)
	frame=Transform3D.IDENTITY

var home_book
var citizens
func _ready():
	var then=Time.get_ticks_msec()
	rng.seed=47231
	textures()
	fittings()
	plans=JSON.parse_string(FileAccess.get_file_as_string("res://storm_rooms.json"))
	for paint in SHUTTERS:panel_set(Color(paint))
	home_book=JSON.parse_string(FileAccess.get_file_as_string("res://storm_home.json"))
	for key in home_book.changes:plans[int(key)].items=home_book.changes[key]
	var data={}
	for f in JSON.parse_string(FileAccess.get_file_as_string("res://stormbloom.json")).features:data[f.id]=f
	settlement=JSON.parse_string(FileAccess.get_file_as_string("res://storm_lots.json"))
	surroundings(data)
	# Keep the original architecture stream independent of paving and port details.
	rng.state=6189527624339357137
	for shape in data.buildings.coordinates:
		var outline=ring(shape[0])
		building_polys.append(polygon(outline))
		build_lot(homes,outline,settlement.assignments[homes])
		assert(levels[-1]==int(home_book.levels[homes-1]))
		if homes%10==0:flush()
	flush()
	glaze()
	dress_lanes(building_polys,settlement.walls,tree_sites)
	furnish_city()
	for i in tree_sites.size():
		var p=vec(tree_sites[i])
		broadleaf(p,2.62 if i<3 else randf2(2.1,3.86))
		if i%15==14:flush()
	flush()
	plant_canopies()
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
	var target=entrances[7]
	views=[["Market",Vector3(-3,0,6),1.27,-.075],
		["West road",paths[0][3],.79,.015],
		["Waterfront",Vector3(10,0,12),-1.26,-.28],
		["Door",target.origin+target.basis.z*2.25,target.basis.get_euler().y,0.],
		["City",Vector3.ZERO,0.,0.]]
	start_view(0)
	span=564
	var ui=CanvasLayer.new()
	add_child(ui)
	ui.add_child(hud)
	hud.position=Vector2(18,15)
	hud.add_theme_constant_override("outline_size",5)
	print("Stormbloom ",homes," buildings ",triangles," triangles ",Time.get_ticks_msec()-then,"ms")
	if "--storm-check" in OS.get_cmdline_user_args():check()
	else:
		citizens=preload("res://storm_population.gd").new()
		add_child(citizens)
		citizens.setup(self)

func start_view(i):
	super.start_view(i)
	room_id=-1
	near_id=-1
	if overhead:focus=Vector3(-75,0,-22)
func _input(e):
	if citizens and citizens.inspector.handle(e):return
	super._input(e)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_E and not overhead:interact()
func _physics_process(dt):
	prompt=""
	advance_doors(dt)
	var dir=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).normalized().rotated(U,yaw)
	if citizens and citizens.inspector.typing():dir=Vector3.ZERO
	cam.environment.fog_density=.0 if overhead else .00105
	if overhead:
		focus+=dir*span*dt*.48
		cam.set_orthogonal(span,.15,1350)
		cam.rotation=Vector3(-.86,yaw,0)
		cam.position=focus+cam.basis.z*460
	else:
		player.velocity=dir*(10. if Input.is_key_pressed(KEY_SHIFT) else 4.1)
		player.move_and_slide()
		follow_stair()
		if player.position.length()>720:player.position=player.position.normalized()*720
		cam.set_perspective(67,.09,920)
		cam.rotation=Vector3(pitch,yaw,0)
		cam.position=player.position+U*.76
	var dry=overhead or player.position.x< -110
	materials[WATER].set_shader_parameter("aerial",dry)
	if not dry:
		reflection.size=Vector2i(720,roundi(720.*get_viewport().size.y/get_viewport().size.x))
		reflection.render_target_update_mode=SubViewport.UPDATE_ONCE
		reflected.position=Vector3(cam.position.x,2.*TIDE-cam.position.y,cam.position.z)
		reflected.rotation=Vector3(-pitch,yaw,0)
		reflected.fov=cam.fov
	near_id=-1
	var closest=2.65
	if not overhead and player.position.y<1.39:
		for j in entrances.size():
			if room_id>=0 and room_id!=j:continue
			var loc=entrances[j].affine_inverse()*player.position
			if room_id<0 and loc.z<-.1:continue
			var dist=v2(loc).length()
			if dist>=closest:continue
			var target=entrances[j].origin+U*1.3
			var ray=PhysicsRayQueryParameters3D.create(cam.position,target)
			ray.exclude=[player.get_rid(),leaves[j].get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
			near_id=j
			closest=dist
	hud.text="STORMBLOOM    1 Market     2 Road     3 Quay     4 Door     5 City      /      WASD   Drag   Tab   H   Esc"
	if room_id>=0 and not overhead:
		hud.text+="    Floor %d / %d"%[1+roundi((player.position.y-.91)/STOREY),levels[room_id]]
	if not prompt.is_empty():hud.text+="    "+prompt
	elif near_id>=0 and not overhead:
		var action="Close" if leaves[near_id].has_meta("opened") else "Open"
		if door_motion.has(near_id):action="Reverse"
		hud.text+="    E   "+action+" door"

	if citizens:hud.text+=citizens.status()

func shot(name):
	for j in 6:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var pic=get_viewport().get_texture().get_image()
	pic.save_png(OS.get_environment("AP_CAPTURE")+"/bloom-"+str(name)+".png")
func check():
	hud.hide()
	var expected_joins=0
	for i in homes:expected_joins+=building_polys[i].size()*levels[i]
	assert(checked_joins+welded_joins==expected_joins,"Incomplete wall coverage")
	print("Wall joins ",checked_joins," including ",overlapping_joins," overlapping corners, plus ",welded_joins," welded slivers")
	# View a recessed plaster corner from the upper floor, looking out to the street.
	start_view(0)
	var corner=building_polys[36][5]
	var inset=Vector3(-1.,0.,.53).normalized()
	player.position=Vector3(corner.x,.91+STOREY,corner.y)+inset*1.85
	yaw=atan2(inset.x,inset.z)
	pitch=-.13
	await shot("corner")
	# The tiny return in home 57 used to be shorter than the facade setback.
	corner=building_polys[57][2]
	inset=Vector3(-1.,0.,.73).normalized()
	player.position=Vector3(corner.x,.91+STOREY,corner.y)+inset*1.6
	yaw=atan2(inset.x,inset.z)
	await shot("return-wall")
	for i in views.size():
		start_view(i)
		await shot(i)
		print("view ",i," clear ",not player.test_move(player.global_transform,X*.05))
	var closed=[]
	var blocked=[]
	for j in leaves.size():
		var entry=entrances[j]
		var from=entry.translated_local(Vector3(0,.91,1.))
		if not player.test_move(from,-entry.basis.z*2.2):closed.append(j)
		turn_door(j,true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for j in leaves.size():
		var entry=entrances[j]
		var from=entry.translated_local(Vector3(0,.91,1.))
		var info=KinematicCollision3D.new()
		if player.test_move(from,-entry.basis.z*2.2,info) or player.test_move(entry.translated_local(Vector3(0,.91,-1.2)),entry.basis.z*2.2,info):
			blocked.append(j)
			print("blocked ",j," local hit ",entry.affine_inverse()*info.get_position())
		turn_door(j,false)
	print("closed failures ",closed," open failures ",blocked)
	start_view(3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	interact()
	await get_tree().create_timer(.18).timeout
	print("Door moving ",door_motion.has(7) and door_motion[7].x>0. and door_motion[7].x<1.)
	await get_tree().create_timer(.47).timeout
	await shot("open")
	print("walk inside from street ",player.move_and_collide(-entrances[7].basis.z*3.53)==null)
	player.position=entrances[7]*Vector3(0,.91,-2.18)
	yaw+=.61
	pitch=-.15
	await shot("inside")
	await get_tree().physics_frame
	interact()
	await get_tree().create_timer(.62).timeout
	print("Closed from inside ",player.test_move(player.global_transform,entrances[7].basis.z*3.36))
	interact()
	await get_tree().create_timer(.62).timeout
	var collision=player.move_and_collide(entrances[7].basis.z*3.58)
	print("Exit ",collision==null)
	await get_tree().physics_frame
	interact()
	await get_tree().create_timer(.64).timeout
	print("Closed outside ",player.test_move(player.global_transform,-entrances[7].basis.z*2.83))
	var failures=[]
	var flights=0
	for id in levels.size():
		var axis=stairs[id]
		var run=plans[id].stair[4]
		for floor_index in range(levels[id]-1):
			flights+=1
			for ascending in [true,false]:
				player.position=axis*Vector3(0,.91+(floor_index+(0 if ascending else 1))*STOREY,-.5 if ascending else run+.5)
				room_id=id
				for k in 40:
					if player.move_and_collide(axis.basis.z*(1 if ascending else -1)*(run+1.)/40.)!=null:
						failures.append([id,floor_index,ascending,k])
						break
					follow_stair()
				if abs(player.position.y-(.91+(floor_index+(1 if ascending else 0))*STOREY))>.01:
					failures.append([id,"height"])
	print("Stairs ",flights," failures ",failures.size()," ",failures.slice(0,8))
	var house=7
	var basis_stair=stairs[house]
	var run_stair=plans[house].stair[4]
	player.position=basis_stair*Vector3(0,.91,-.6)
	yaw=basis_stair.basis.get_euler().y+PI
	pitch=.31
	await shot("steps")
	player.position=basis_stair*Vector3(0,.91+STOREY,run_stair+.57)
	yaw+=PI-.97
	pitch=-.27
	await shot("bedroom")
	player.position=entrances[house]*Vector3(0,.91+STOREY,-2.5)
	yaw=entrances[house].basis.get_euler().y+PI
	pitch=-.12
	await shot("panes")
	for level in levels[house]:
		for it in plans[house].items[level]:
			if it[0] not in ["bed","table","desk","hearth"]:continue
			var point=Vector3(it[1],.91+level*STOREY,it[2])
			var view=Vector3(-it[4],0,it[3])*2.8+Vector3(it[3],0,it[4])*1.23
			player.position=point+view
			yaw=atan2(view.x,view.z)
			pitch=-.27
			await shot(it[0]+str(level))
	start_view(3)
	await get_tree().physics_frame
	turn_door(7,true)
	player.position=entrances[7]*Vector3(0,.91,-.84)
	await get_tree().physics_frame
	interact()
	for j in 24:advance_doors(.02)
	print("Door stops for player ",prompt!="")
	interact()
	for j in 28:advance_doors(.02)
	print("Reversed open ",leaves[7].has_meta("opened") and not door_motion.has(7))
	turn_door(7,false)
	start_view(0)
	for j in [1,3,5,7,8]:
		var pt=paths[0][j]
		var tangent=(paths[0][j+1]-pt).normalized()
		player.position=pt+U*.91
		yaw=atan2(-tangent.x,-tangent.z)
		pitch=-.04
		await shot("route"+str(j))
	var tested=0
	var stopped=[]
	for path in paths:
		for j in range(1,path.size()):
			if player.test_move(Transform3D(Basis(),path[j-1]+U*.91),path[j]-path[j-1]):stopped.append(path[j])
			tested+=1
	print("road checks ",tested," blocked ",stopped)
	var dock_failures=[]
	for j in piers.size():
		var dock=piers[j]
		var pose=dock[0]
		var length=dock[1]
		var start=pose.translated_local(Vector3(0,.91,-1.))
		var end=pose.translated_local(Vector3(0,.91,length-.6))
		var travel=pose.basis.z*(length+.4)
		if player.test_move(start,travel) or player.test_move(end,-travel):dock_failures.append(j)
		if not player.test_move(end,pose.basis.z*1.):dock_failures.append(j)
		for side in [-1,1]:
			if not player.test_move(pose.translated_local(Vector3(0,.91,3.)),pose.basis.x*side*1.7):dock_failures.append(j)
	print("Docks ",piers.size()," failures ",dock_failures)
	player.position=Vector3(10,.91,12)
	yaw=-1.26
	pitch=-.28
	await shot("harbor")
	player.position=Vector3(26,.91,9)
	yaw=1.00
	pitch=-.16
	await shot("return")
	player.position=Vector3(23,.91,-2.6)
	yaw=.44
	pitch=-.36
	await shot("tide")
	player.position=Vector3(-41,.91,11)
	yaw=.09
	pitch=-.28
	await shot("turn")
	start_view(4)
	span=27.
	focus=paths[0][1]+Z*3.
	await shot("junction")
	focus=Vector3(13,0,0)
	span=61.
	await shot("port")
	start_view(0)
	player.position=Vector3(-1,.91,4)
	yaw=-2.35
	pitch=.31
	await shot("tree")
	pitch=-.1
	await shot("beds")
	player.position=Vector3(-20,.91,11)
	yaw=-.38
	pitch=-.23
	await shot("connection")
	# Look along a few lanes with wash lines from a walkable approach.
	var samples=0
	for point in line_views:
		var origin=Vector3(point.x,.91,point.z)
		for k in 16:
			var offset=radial(k*PI/8.)*6.
			if player.test_move(Transform3D(Basis(),origin),offset):continue
			player.position=origin+offset
			yaw=atan2(offset.x,offset.z)
			pitch=.31
			await shot("wash"+str(samples))
			samples+=1
			break
		if samples==3:break
	print("Laundry approach views ",samples)
	player.position=Vector3(-207.9,.91,30)
	yaw=PI
	pitch=-.23
	await shot("wallroad")
	start_view(4)
	span=102.
	focus=Vector3(-184,0,145)
	await shot("keep")
	span=76.
	focus=Vector3(-38,0,11)
	await shot("roofs")
	span=123.
	focus=Vector3(-115,0,55)
	await shot("district")
	get_tree().quit()


