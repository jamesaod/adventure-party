extends Node3D
## Stormbloom waterfront. Distances in metres, boat bows point along local +Z.
const TIDE=-1.08
const UP=Vector3.UP
# Half length, half beam, waterline in source coordinates, deck height.
const TYPES={
	"Tender":[2.,.94,.43,.49],"Row":[2.69,.99,.37,.46],
	"Fishing":[4.51,1.23,1.27,1.38],"Work":[4.25,1.44,.52,.65],
	"Longboat":[4.21,.87,-.13,.04],"Cutter":[7.14,2.54,1.68,2.61],
	"Trader":[16.52,3.73,1.87,2.83],"Guard":[19.87,5.16,3.47,6.55],
	"Stripe":[7.62,2.47,.00,.27],"Deer":[9.89,2.12,.12,.66],"Dragon":[12.92,4.38,.26,1.04]
}
const RADIUS=49.
const STRAIGHT=168.
const LOOP=2.*STRAIGHT+TAU*RADIUS
var boats=[]
var merchants=[]
var wharf=[]
var stations={}
var hulls={}
var elapsed=0.
var browse=false
var view=-1
var water
var cord=StandardMaterial3D.new()
var cuts=PackedVector4Array()
var sizes=PackedVector4Array()

func load_fleet(cast):
	var file=FileAccess.open("res://storm_fleet.bin",FileAccess.READ)
	file.seek_end(-4)
	var size=file.get_32()
	file.seek_end(-4-size)
	var source=JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
	cast.load_parts(file,source.parts)
	var materials={}
	for id in source.images:
		var img=Image.new()
		var err=img.load_png_from_buffer(cast.unpack(file,source.images[id]))
		assert(err==OK)
		if img.get_width()>2048:img.shrink_x2()
		img.generate_mipmaps()
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=ImageTexture.create_from_image(img)
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.roughness=.88
		materials[id]=mat
	for kind in source.boats:
		hulls[kind]=[]
		for part in source.boats[kind]:
			var mesh=cast.meshes[part[0]]
			mesh.surface_set_material(0,materials[part[1]])
			hulls[kind].append(mesh)

# Interpolate the exact stone wall alignment at a given north/south position.
func edge(z):
	for i in range(1,wharf.size()):
		var a=wharf[i-1]
		var b=wharf[i]
		if z>=minf(a.z,b.z) and z<=maxf(a.z,b.z):
			return a.lerp(b,inverse_lerp(a.z,b.z,z))
	assert(false,"Station outside quay")
	return Vector3.ZERO

func outward(z):
	var v=edge(z+.05)-edge(z-.05)
	return Vector3(v.z,0,-v.x).normalized()

func fishing_routes(sim,book):
	# Keep the original jobs and approach paths. The first angler on each
	# pier branches off at its landward end and walks along the coping.
	var stops=[15.,2.,-31.4,-45.,48.,25.8]
	for i in sim.world.docks.size():
		var dock=sim.world.docks[i]
		var z=stops[i]
		var n=outward(z)
		var pt=sim.town.v2(edge(z)-n*.87)
		var id=sim.points.size()
		sim.points.append(pt)
		stations[id]=pt
		sim.facing[id]=sim.town.v2(n)
		for path in book.routes:
			if path[-1]==dock[2]:
				path.resize(path.size()-3)
				path.append(id)
			elif path[0]==dock[2]:
				path.pop_front()
				path.pop_front()
				path[0]=id

func setup(sim):
	load_fleet(sim.cast)
	water=sim.town.materials[sim.town.WATER]
	cord.albedo_color=Color("957248")
	for dock in sim.world.docks:
		sim.facing[int(dock[-1])]=sim.points[int(dock[0])].direction_to(sim.points[int(dock[-1])])
	# Alongside the stone face in the gaps between pairs of piers.
	for spec in [["Cutter",-15.,1.],["Tender",20.5,-1.],["Row",36.8,1.]]:
		var z=spec[1]
		var n=outward(z)
		var forward=Vector3(-n.z,0,n.x)*spec[2]
		var ship=spawn(spec[0],edge(z)+n*(TYPES[spec[0]][1]+.51),forward)
		for end in [-1.,1.]:
			var anchor=edge(z+end*ship.half*.86*spec[2])
			belay(sim,ship,anchor-n*.16,end,-spec[2],false)
	# Moor to the actual pier posts, keeping the seaward ends free for rods.
	for spec in [["Work",0,1.],["Longboat",3,-1.],["Fishing",4,1.]]:
		var dock=sim.world.docks[spec[1]]
		var a=sim.points[int(dock[0])]
		var f=a.direction_to(sim.points[int(dock[-1])])
		var forward=Vector3(f.x,0,f.y)
		var side=forward.cross(UP)*spec[2]
		var origin=Vector3(a.x,0,a.y)-forward*3.2
		var ship=spawn(spec[0],origin+forward*8.12+side*(1.53+TYPES[spec[0]][1]),forward)
		for end in [-1.,1.]:
			var anchor=origin+forward*(4.89 if end<0 else 11.14)+side*1.08
			belay(sim,ship,anchor,end,spec[2],true)
	merchants.append(spawn("Trader",Vector3(38.4,0,-29),Vector3.BACK))
	for spec in [["Stripe",64.],["Deer",134.],["Guard",350.],["Dragon",562.]]:
		spawn(spec[0],Vector3.ZERO,Vector3.BACK,spec[1])
	merchants.append(spawn("Cutter",Vector3(86.4,0,30),Vector3.FORWARD))
	for ship in boats:outfit(sim,ship)
	advance(0.)
	if "--harbor-check" in OS.get_cmdline_user_args():verify.call_deferred(sim)

func spawn(kind,center,heading,offset=-1.):
	var group=Node3D.new()
	group.name=kind
	add_child(group)
	for mesh in hulls[kind]:
		var part=MeshInstance3D.new()
		part.mesh=mesh
		group.add_child(part)
	var dim=TYPES[kind]
	var ship={"kind":kind,"node":group,"at":center,"yaw":atan2(heading.x,heading.z),"half":dim[0],"beam":dim[1],"draft":dim[2],"deck":dim[3],"phase":boats.size()*2.41,"offset":offset,"lines":[],"crew":[]}
	boats.append(ship)
	cuts.append(Vector4.ZERO)
	sizes.append(Vector4(ship.half,ship.beam,float(offset>=0.),0.))
	return ship

func belay(sim,ship,point,end,side,pier):
	if not pier:
		sim.cast.pole(self,point,point+UP*.36,.106,"474344")
		sim.cast.pole(self,point+UP*.31,point+UP*.4,.14,"373634")
	var anchor=point+UP*(.56 if pier else .28)
	var tie=Vector3(side*ship.beam*.65,ship.deck+(.48 if ship.kind=="Cutter" else .34),ship.half*end*.61)
	var segments=[]
	for j in 5:
		var rope=MeshInstance3D.new()
		var mesh=CylinderMesh.new()
		mesh.radial_segments=5
		mesh.top_radius=.022
		mesh.bottom_radius=.022
		mesh.height=1.
		rope.mesh=mesh
		rope.material_override=cord
		add_child(rope)
		segments.append(rope)
	ship.lines.append([anchor,tie,segments])

func outfit(sim,ship):
	var kind=ship.kind
	if kind=="Work":
		for s in [-1,1]:
			for j in 2:sim.cast.prop(ship.node,"Barrel",Vector3(.36*s,ship.deck,j*.75-.55),.79,j)
	if kind=="Fishing":
		for z in [-1.4,1.4]:sim.cast.prop(ship.node,"Basket",Vector3(0,ship.deck,z),.89,z)
	if kind in ["Row","Tender","Fishing","Longboat","Work"]:return
	var count=2 if kind in ["Stripe","Deer","Cutter"] else 4
	for j in count:
		var body=sim.cast.actor(ship.node)
		var side=1 if j%2==0 else -1
		var gender="Female" if (j+boats.find(ship))%3==0 else "Male"
		var look=["Peasant_"+gender+"_01","Hair_07" if gender=="Male" else "Hair_03",""]
		sim.cast.dress(body,{"look":look,"height":.977,"dye":(j*2+boats.find(ship))%15})
		body.position=Vector3(side*minf(ship.beam*.45,1.45),ship.deck,ship.half*(.24 if j<2 else -.29))
		body.rotation.y=side*.52
		for s in [-1,1]:
			var suffix="_L" if s>0 else "_R"
			body.set_bone_pose_rotation(sim.cast.indices["Shoulder"+suffix],Quaternion(Vector3.BACK,-s*1.38))
			body.set_bone_pose_rotation(sim.cast.indices["Elbow"+suffix],Quaternion(Vector3.UP,-s*.34))
		ship.crew.append([body,sim.cast.indices.Head,j*1.7])

# An offshore circuit with continuous tangents. Every ship keeps the same
# speed along the curve so faster traffic can never overtake in the narrows.
func lane(d):
	var t=fposmod(d,LOOP)
	var half=STRAIGHT*.5
	var west=106.
	if t<STRAIGHT:return Vector3(west,0,t-half)
	t-=STRAIGHT
	if t<PI*RADIUS:return Vector3(west+RADIUS*(1.-cos(t/RADIUS)),0,half+RADIUS*sin(t/RADIUS))
	t-=PI*RADIUS
	if t<STRAIGHT:return Vector3(west+RADIUS*2.,0,half-t)
	t-=STRAIGHT
	return Vector3(west+RADIUS*(1.+cos(t/RADIUS)),0,-half-RADIUS*sin(t/RADIUS))

func advance(dt):
	elapsed+=dt
	for i in boats.size():
		var b=boats[i]
		var ship=b.node
		var t=elapsed+b.phase
		var heading=b.yaw
		var at=b.at
		if b.offset>=0.:
			var distance=b.offset+elapsed*2.07
			at=lane(distance)
			var dir=lane(distance+1.)-lane(distance-1.)
			heading=atan2(dir.x,dir.z)
		if b.has("merchant"):
			sizes[i].z=b.wash
		var sway=clampf(5./b.half,.28,1.)
		var height=.043*sin(t*1.41)+.016*sin(t*2.31)
		ship.position=at+UP*(TIDE-b.draft+height)
		ship.rotation=Vector3(.009*cos(t*1.04)*sway,heading+.005*sin(t*.72),.022*sin(t*1.31)*sway)
		cuts[i]=Vector4(at.x,at.z,sin(heading),cos(heading))
		for a in b.crew:a[0].set_bone_pose_rotation(a[1],Quaternion(UP,.36*sin(t*.79+a[2])))
		for line in b.lines:
			var start=line[0]
			var end=ship.transform*line[1]
			var prev=start
			for j in 5:
				var u=(j+1)*.2
				var next=start.lerp(end,u)-UP*(.64*u*(1.-u))
				var rod=line[2][j]
				rod.position=(prev+next)*.5
				rod.quaternion=Quaternion(UP,prev.direction_to(next))
				rod.scale.y=prev.distance_to(next)+.005
				prev=next
	water.set_shader_parameter("boats",cuts)
	water.set_shader_parameter("hull_sizes",sizes)
	water.set_shader_parameter("boat_count",boats.size())
	water.set_shader_parameter("sea_clock",elapsed)

func visit(sim):
	var views=[
		[Vector3(8.6,.91,-5.),Vector3(15.,2.45,-13.)],
		[Vector3(9.9,.91,11.95),Vector3(14.,.42,15.9)],
		[Vector3(14.2,.91,46.7),Vector3(23.,-.2,44.4)],
		[Vector3(23.4,.91,-3.86),Vector3(67.,3.3,1.)]]
	view=(view+1)%views.size()
	var v=views[view]
	sim.town.start_view(2)
	sim.town.player.position=v[0]
	var dir=v[0]+UP*.76-v[1]
	sim.town.yaw=atan2(dir.x,dir.z)
	sim.town.pitch=-asin(dir.normalized().y)
	sim.refresh()

func verify(sim):
	while not sim.street_ready:await get_tree().process_frame
	var town=sim.town
	town.hud.hide()
	sim.seek(600.)
	var bad=[]
	var mooring_gap=INF
	for i in 6:
		var boat=boats[i]
		var dir=Vector3(sin(boat.yaw),0,cos(boat.yaw))
		for end in [-1.,1.]:
			for side in [-1.,1.]:
				var corner=boat.at+dir*boat.half*end+UP.cross(dir)*boat.beam*side
				mooring_gap=minf(mooring_gap,corner.x-edge(corner.z).x)
				for line in sim.dock_lines:
					var pt=town.v2(corner)
					var near=Geometry2D.get_closest_point_to_segment(pt,line[0],line[1])
					mooring_gap=minf(mooring_gap,pt.distance_to(near)-1.2)
	print("Minimum berth clearance ",mooring_gap)

	var fish=0
	var quay_count=0
	var min_gap=INF
	for p in sim.people:
		sim.locate(p)
		if p.job!="Fisher":continue
		if p.act=="Fishing" and not p.travel:
			fish+=1
			if stations.has(p.stop):quay_count+=1
			for j in 16:
				var pt=p.target+p.dir*(j*.2)
				for b in boats:
					var dir=Vector2(sin(b.node.rotation.y),cos(b.node.rotation.y))
					var delta=pt-town.v2(b.node.position)
					var gap=Vector2(maxf(0.,absf(delta.dot(dir))-b.half),maxf(0.,absf(delta.cross(dir))-b.beam)).length()
					min_gap=minf(min_gap,gap)
	for path in sim.routes:
		if path.size()<2:continue
		if stations.has(path[-1]) or stations.has(path[0]):
			var j=path.size()-1 if stations.has(path[-1]) else 0
			var to=sim.points[path[j]]
			var from=sim.points[path[1 if j==0 else j-1]]
			if not sim.street.clear(sim,from,to):bad.append([from,to])
	print("Harbor ",boats.size()," boats, fishers ",fish," at wharf ",quay_count," minimum casting clearance ",min_gap," blocked routes ",bad)
	var polygon=PackedVector2Array()
	for q in town.quay:polygon.append(town.v2(q))
	var outside=0
	for i in ceili(LOOP):
		var f=lane(i-1.).direction_to(lane(i+1.))
		for a in [-20.,20.]:
			for b in [-8.,8.]:
				if not Geometry2D.is_point_in_polygon(town.v2(lane(i)+f*a+UP.cross(f)*b),polygon):outside+=1
	print("Sea lane outside water ",outside)
	for key in ["cutter","wharf","fishing","harbor"]:
		visit(sim)
		await get_tree().create_timer(.55).timeout
		await town.shot(key)
	town.start_view(4)
	town.span=110.
	town.focus=Vector3(35,0,-2)
	town.yaw=-PI*.5
	await town.shot("berths")
	var p0=boats[7].node.position
	await get_tree().create_timer(.65).timeout
	print("Ship progress ",boats[7].node.position.distance_to(p0))
	sim.rate=3
	await get_tree().process_frame
	p0=boats[7].node.position
	for k in 8:await get_tree().process_frame
	var good=mooring_gap>.05 and bad.is_empty() and min_gap>1. and outside==0 and fish==12 and quay_count==6 and boats[7].node.position==p0
	print("Harbor checks passed ",good)
	get_tree().quit(0 if good else 1)



