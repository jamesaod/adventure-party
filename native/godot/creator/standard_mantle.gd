extends MeshInstance3D
# Whole back panel, rolled shoulder returns and a two-pin front closure.
var sylvan=false
var braid=StandardMaterial3D.new()
var wool=StandardMaterial3D.new()
var gold=StandardMaterial3D.new()
var last=Vector3.ZERO
var drag=Vector3.ZERO
var velocity=Vector3.ZERO
var arm_push=0.
var recoil=PackedFloat32Array()
var previous_body=-1
var trail=PackedFloat32Array()
func _init():
	braid.albedo_color=Color.WHITE
	braid.vertex_color_use_as_albedo=true
	for m in [wool,gold,braid]:
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.91
	wool.albedo_color=Color("29261f")
	gold.metallic=.52
	gold.roughness=.32
	gold.albedo_color=Color("d49b44")
# Project the inner face once per tunic fit. Above 1.415 m the tunic
# and these contact points use the same Spine_03 transform.
var chest_mesh:Mesh
var chest_faces=[]
var chest_samples={}
var hair_contact=PackedVector3Array()
func prepare_fit(source):
	if source==chest_mesh:return
	chest_mesh=source
	chest_samples.clear()
	chest_faces.clear()
	for surface in source.get_surface_count():
		if source.surface_get_material(surface).resource_name!="Forest":continue
		var data=source.surface_get_arrays(surface)
		var points=data[Mesh.ARRAY_VERTEX]
		var ids=data[Mesh.ARRAY_INDEX]
		for i in range(0,ids.size(),3):
			var a=points[ids[i]]
			var b=points[ids[i+1]]
			var d=points[ids[i+2]]
			if maxf(a.y,maxf(b.y,d.y))>1.40 and maxf(a.z,maxf(b.z,d.z))>.02:
				chest_faces.append([a,b,d])

func fit_depth(x,y):
	var key=Vector2(absf(x),y)
	if chest_samples.has(key):return chest_samples[key]
	var start=Vector3(key.x,y,.35)
	var z=0.
	for face in chest_faces:
		var hit=Geometry3D.ray_intersects_triangle(start,Vector3.FORWARD,face[0],face[1],face[2])
		if hit!=null:z=maxf(z,hit.z)
	chest_samples[key]=z
	return z

var wool_mass=2.0
const WOOL_THICKNESS=.020
const WOOL_BEND=2.0
var fit_sources=[]
var fit_triangles=[]
var fitted_points={}
var sleeve_samples=[]
func cache_sleeve(part):
	if not part.skin:return
	var rig=part.get_node(part.skeleton)
	var binds=[]
	var limb=[]
	for i in part.skin.get_bind_count():
		var bone=rig.find_bone(part.skin.get_bind_name(i))
		if bone<0:bone=part.skin.get_bind_bone(i)
		binds.append([bone,part.skin.get_bind_pose(i)])
		limb.append(String(rig.get_bone_name(bone)).begins_with("Shoulder") or String(rig.get_bone_name(bone)).begins_with("Elbow"))
	var samples=[]
	var seen={}
	for surface in part.mesh.get_surface_count():
		var data=part.mesh.surface_get_arrays(surface)
		var points=data[Mesh.ARRAY_VERTEX]
		var bones=data[Mesh.ARRAY_BONES]
		var weights=data[Mesh.ARRAY_WEIGHTS]
		if not bones:continue
		var stride=int(bones.size()/points.size())
		for i in points.size():
			var pt=points[i]
			if seen.has(pt):continue
			var influence=0.
			var pairs=[]
			for j in stride:
				var idx=i*stride+j
				if weights[idx]<=0.:continue
				if limb[bones[idx]]:influence+=weights[idx]
				pairs.append([bones[idx],weights[idx]])
			if influence<.18:continue
			seen[pt]=true
			samples.append([pt,pairs])
	sleeve_samples.append([binds,samples])

func fit_sleeves(rows,sk,space):
	# Rasterize posed arm and sleeve vertices into a rear depth field.
	var depth=PackedFloat32Array()
	depth.resize(48*64)
	depth.fill(10.)
	for batch in sleeve_samples:
		var transforms=[]
		for bind in batch[0]:
			transforms.append(space*sk.get_bone_global_pose(bind[0])*bind[1])
		for sample in batch[1]:
			var pt=Vector3.ZERO
			for pair in sample[1]:pt+=(transforms[pair[0]]*sample[0])*pair[1]
			var x=roundi(pt.x*40.)+24
			var y=roundi(pt.y*40.)
			if x<0 or x>=48 or y<0 or y>=64:continue
			var idx=y*48+x
			depth[idx]=minf(depth[idx],pt.z)
	# Keep contact close. Spread displacement across adjacent cloth vertices.
	for j in range(1,20):
		for k in 25:
			var pt=rows[j][k]
			var x=roundi(pt.x*40.)+24
			var y=roundi(pt.y*40.)
			var z=pt.z
			for v in range(maxi(0,y-1),mini(64,y+2)):
				for u in range(maxi(0,x-1),mini(48,x+2)):
					z=minf(z,depth[v*48+u]-.010)
			rows[j][k].z=z
	# Bridge the sleeve to the hanging section without wrapping under the elbow.
	for k in 25:
		var anchor=0
		for j in range(1,16):
			if rows[j][k].z<rows[anchor][k].z:anchor=j
		var end=mini(26,anchor+12)
		for j in range(anchor+1,end):
			var t=float(j-anchor)/(end-anchor)
			rows[j][k].z=minf(rows[j][k].z,lerpf(rows[anchor][k].z,rows[end][k].z,t))
	for iteration in int(4*WOOL_BEND):
		for j in range(1,20):
			var line=rows[j].duplicate()
			for k in 25:
				var avg=(line[maxi(0,k-1)].z+line[mini(24,k+1)].z+rows[j-1][k].z+rows[j+1][k].z)*.25
				rows[j][k].z=minf(line[k].z,lerpf(line[k].z,avg,.85))

func prepare_contacts(body,tunic,legs):
	var sources=[body.mesh,tunic.mesh if tunic.visible else null,legs.mesh]
	if sources==fit_sources:return
	fit_sources=sources
	sleeve_samples.clear()
	for part in [body,tunic]:
		if part==tunic and not tunic.visible:continue
		cache_sleeve(part)
	fitted_points.clear()
	fit_triangles.clear()
	for mesh in sources:
		if not mesh:continue
		for surface in mesh.get_surface_count():
			if mesh==sources[1] and mesh.surface_get_material(surface).resource_name!="Forest":continue
			var data=mesh.surface_get_arrays(surface)
			var pts=data[Mesh.ARRAY_VERTEX]
			var ids=data[Mesh.ARRAY_INDEX]
			for i in range(0,ids.size() if ids!=null else pts.size(),3):
				var a=pts[ids[i] if ids!=null else i]
				var b=pts[ids[i+1] if ids!=null else i+1]
				var d=pts[ids[i+2] if ids!=null else i+2]
				if maxf(a.y,maxf(b.y,d.y))<.78 or minf(a.y,minf(b.y,d.y))>1.60:continue
				fit_triangles.append([a,b,d,minf(a.x,minf(b.x,d.x)),maxf(a.x,maxf(b.x,d.x))])

func contact_point(key,point,axis):
	if fitted_points.has(key):return fitted_points[key]
	var origin=point+axis*.25
	var best=.46
	var result=point
	for tri in fit_triangles:
		if origin.x<tri[3] or origin.x>tri[4]:continue
		var hit=Geometry3D.ray_intersects_triangle(origin,-axis,tri[0],tri[1],tri[2])
		if hit!=null and origin.distance_to(hit)<best:
			best=origin.distance_to(hit)
			result=hit+axis*.004
	fitted_points[key]=result
	return result

var fabric=[]
var grounded_wool=false
func floor_point(p):
	if grounded_wool:p.y=maxf(.014,p.y)
	return p
func panel(out,rows,mat):
	if mat==wool:
		fabric.append(rows)
		return
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var n=rows[0].size()
	for j in rows.size():
		for k in n:
			if mat==braid:
				var fade=[0.,.32,.94,.94,.32,0.][k]
				st.set_color(wool.albedo_color.lerp(Color("756c40"),fade).srgb_to_linear())
			st.add_vertex(floor_point(rows[j][k]))
			if j and k:
				var i=j*n+k
				for x in [i-n-1,i-n,i,i-n-1,i,i-1]:st.add_index(x)
	st.generate_normals()
	st.commit(out)
# Shared, immutable clip geometry. Per-instance material overrides preserve dyes.
static var banks={}
var replaying=false
var held_live=0.
var prior_clip=""
var prior_root=Transform3D.IDENTITY
var stationary_time=0.
var was_moving=false
var steering_arc=0.
var replay_count=0
var live_count=0

func load_cycle(sex,action,kind="sylvan"):
	var key="%s_%d_%d"%[kind,sex,action]
	if banks.has(key):return banks[key]
	var path="res://creator/%s.bin"%key
	if not FileAccess.file_exists(path):return {}
	var file=FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not file:return {}
	var bank=file.get_var(false)
	if not bank is Dictionary or bank.get("version")!=1 or bank.frames.is_empty():return {}
	bank.meshes=[]
	bank.meshes.resize(bank.frames.size())
	banks[key]=bank
	return bank

func motion_ready(c,dt):
	var action=c.pose.selected
	var clip=str(c.player.assigned_animation)
	var root=c.actor.global_transform
	held_live=maxf(0.,held_live-dt)
	if prior_clip!="":
		var speed=root.origin.distance_to(prior_root.origin)/maxf(dt,.001)
		# A render frame can fall between two fixed movement ticks. Require
		# sustained rest and trigger only once per stop, even above 60 FPS.
		if speed>.12:
			stationary_time=0.
			was_moving=was_moving or speed>.50
		elif was_moving:
			stationary_time+=dt
			if stationary_time>=.065:
				held_live=maxf(held_live,.16)
				was_moving=false
		# Integrate signed heading so small alternating avoidance turns cancel.
		steering_arc=steering_arc*exp(-dt*6.)+prior_root.basis.z.signed_angle_to(root.basis.z,Vector3.UP)
		if absf(steering_arc)>.86:
			held_live=maxf(held_live,.16)
			steering_arc=0.
		if clip!=prior_clip:held_live=maxf(held_live,.22 if action==1 else .13)
	else:
		stationary_time=0.
		steering_arc=0.
		was_moving=false
	prior_root=root
	prior_clip=clip
	return held_live<=0.

func replay(c,dt):
	var action=c.pose.selected
	var sex=c.body_select.selected
	var clip=str(c.player.assigned_animation)
	if not motion_ready(c,dt) or get_meta("force_live",false) or not is_equal_approx(wool_mass,2.):return false
	if not c.parts.SylvanTunic.visible or clip.is_empty():return false
	var bank=load_cycle(sex,action)
	if bank.is_empty() or bank.clip!=clip or not is_equal_approx(bank.duration,c.player.current_animation_length):return false
	for key in c.zones[sex]:
		if c.zones[sex][key]!=bank.zones.get(key,null):return false
	var phase=clampf(c.player.current_animation_position/bank.duration,0.,1.)
	if action==5 and phase>.78:return false
	var n=bank.frames.size()
	var index=roundi(phase*(n-1 if action==5 else n))%n
	var sample=bank.frames[index]
	if bank.meshes[index]==null:
		var out=ArrayMesh.new()
		for i in bank.layout.size():
			var a=bank.layout[i][0].duplicate()
			a[Mesh.ARRAY_VERTEX]=sample[i+1][0]
			a[Mesh.ARRAY_NORMAL]=sample[i+1][1]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		bank.meshes[index]=out
		# Geometry is on the renderer now. Only hair contacts remain on the CPU.
		sample.resize(1)
	mesh=bank.meshes[index]
	if not replaying:
		for i in bank.layout.size():
			set_surface_override_material(i,[wool,gold,braid][bank.layout[i][1]])
	hair_contact=sample[0]
	replaying=true
	replay_count+=1
	return true

func update(c,dt,skirt):
	if sylvan:
		if visible and skirt.is_empty() and replay(c,dt):return
		if replaying:
			for i in get_surface_override_material_count():set_surface_override_material(i,null)
			replaying=false
			last=Vector3.ZERO
		if not visible:
			prior_clip=""
			held_live=0.
		else:live_count+=1
	update_live(c,dt,skirt)

func update_live(c,dt,skirt):
	if not visible:
		last=Vector3.ZERO
		trail.clear()
		return
	var sk=c.parts.Head.get_parent()
	var space=c.actor.global_transform.affine_inverse()*sk.global_transform
	var id=sk.find_bone("Spine_03")
	var xf=space*sk.get_bone_global_pose(id)*sk.get_bone_global_rest(id).affine_inverse()*space.affine_inverse()
	grounded_wool=sylvan and c.pose.selected==5
	var center=xf*Vector3(0,1.52,-.13)
	var male=c.body_select.selected==1
	var span=(.232 if male else .214)+.031*c.zones[int(male)].get("Shoulders" if male else "Shoulder Width",0)*.01
	var wind=[.016,.0,.018,.038,.064,.0][c.pose.selected]
	if sylvan:wind*=.25/wool_mass
	if last==Vector3.ZERO or previous_body!=int(male) or center.distance_to(last)>.25 or c.pose.selected==5:
		# Discard stored motion on re-equip, body changes or pose discontinuities.
		initialized=false
		pos_grid.clear()
		speeds.clear()
		links.clear()
		last=center
		previous_body=int(male)
		velocity=Vector3.ZERO
		drag=Vector3.ZERO
		trail.clear()
		recoil.clear()
	dt=clampf(dt,.0001,.12)
	var steps=clampi(ceili(dt*100.),1,12)
	var tick=clampf(dt,0.,.12)/steps
	var root:Transform3D=c.actor.global_transform
	if initialized and dt>0. and dt<.1 and root.origin.distance_to(previous.origin)<.6:
		var vel=(root.origin-previous.origin)/dt
		var yaw=previous.basis.z.signed_angle_to(root.basis.z,Vector3.UP)/dt
		var accel=root.basis.inverse()*(vel-old_velocity)/dt
		# Integrate a continuous turn and release its limit after the turn ends.
		if absf(yaw)>.25:
			if yaw*turn_arc<0.:turn_arc=0.
			turn_arc=clampf(turn_arc+yaw*dt,-PI,PI)
		else:
			turn_arc*=exp(-dt*3.)
		var hard_turn=smoothstep(1.60,2.35,absf(turn_arc))
		reversal=lerpf(reversal,hard_turn,1.-exp(-dt*(28. if hard_turn>reversal else 6.)))
		var stop_force=clampf(-accel.z*.004,0.,.13)*(1.-smoothstep(.2,1.,absf(yaw)))
		var goal=Vector2(clampf(.095*yaw-.003*accel.x,-.395,.395),clampf(-.007*accel.z,-.075,.19))
		for it in steps:
			brake_speed+=((stop_force-braking)*145.-brake_speed*10.)*tick
			braking+=brake_speed*tick
			response+=((goal-lag)*104.-response*9.2)*tick
			lag+=response*tick
			for side in 2:
				var sign_x=2.*side-1.
				var load=clampf(goal.x*sign_x/.395,-1.,1.)
				var target_tip=Vector2(goal.x*(1.+.18*load),goal.y+.20*load)
				var spring=74.-16.*load
				tip_speed[side]+=((target_tip-tip[side])*spring-tip_speed[side]*7.9)*tick
				tip[side]+=tip_speed[side]*tick
		old_velocity=vel
	else:
		turn_arc=0.
		reversal=0.
		braking=0.
		brake_speed=0.
		old_velocity=Vector3.ZERO
		lag=Vector2.ZERO
		response=Vector2.ZERO
		tip=[Vector2.ZERO,Vector2.ZERO]
		tip_speed=[Vector2.ZERO,Vector2.ZERO]
	initialized=true
	previous=root
	var target=Vector3(0,0,-wind)-((center-last)/maxf(dt,.001)).limit_length(2.)*.022
	last=center
	for step in steps:
		var h=tick
		velocity+=((target-drag)*52.-velocity*14.)*h
		drag+=velocity*h
	var out=ArrayMesh.new()
	var arms=[]
	for side in ["_L","_R"]:
		var shoulder=space*sk.get_bone_global_pose(sk.find_bone("Shoulder"+side)).origin
		var elbow=space*sk.get_bone_global_pose(sk.find_bone("Elbow"+side)).origin
		var hand=space*sk.get_bone_global_pose(sk.find_bone("Hand"+side)).origin
		arms.append([shoulder,elbow,.112])
		arms.append([elbow,hand,.118])
	arm_push=0.
	var highest=-1.0
	var heels=PackedVector3Array()
	if skirt.is_empty():
		for side in ["_L","_R"]:
			var ankle=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side)).origin
			var knee=space*sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
			var foot=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side))*sk.get_bone_global_rest(sk.find_bone("Ankle"+side)).affine_inverse()*space.affine_inverse()
			for z in [-.076,.04,.19]:heels.append(foot*Vector3(.114 if side=="_L" else -.114,.01,z))
			for m in 6:heels.append(ankle.lerp(knee,m*.2))
	for pt in heels:highest=maxf(highest,pt.y+.62)
	var limits=PackedFloat32Array()
	var rows=[]
	for j in 29:
		var t=j/28.
		var row=[]
		for k in 9:
			var x=(k-4)/4.
			var a=x*PI*.5
			var width=span+.026*sin(t*PI)+.098*t
			var top=xf*Vector3(span*x,1.501+.019*x*x,-.155+.036*x*x)
			var v:Vector3=top+Vector3((width-span)*x,-1.367*t,-.011*t-.08*wind*t+.009*t*sin(5.*PI*x+.7*t))
			v+=drag*t*t*.55
			v.y+=t*t*(.48*drag.z*drag.z+.028*x*x+.009*cos(6*PI*x))
			v.z+=.052*t*x*x
			# Keep upper contact relative to the tilted back, then transition to the pelvis.
			var spine=xf*Vector3(span*x,1.501-1.367*t,-.153+.045*x*x)
			# Project onto the back at the cloth vertex height, accounting for forward lean.
			var slope=xf.basis.y.z/maxf(.45,xf.basis.y.y)
			if sylvan:slope=clampf(slope,-1.05,1.05)
			var back=spine.z+(v.y-spine.y)*slope-.018-.014*x*x
			var contact=lerpf(minf(back,lerpf(top.z,-.124+.025*x*x,smoothstep(0.,.21,t))),-.158+.049*x*x,smoothstep(.12,.35,t))
			if not skirt.is_empty() and v.y<1.13:
				var r=clampi(roundi((1.095-v.y)/.057),0,17)
				for n in range(10,23):
					var p=skirt[r*32+n]
					contact=minf(contact,p.z-.012-.011*smoothstep(.55,1.,t)+absf(p.x-v.x)*.33)
			if skirt.is_empty():
				var hip=-.211+.045*x*x
				hip=lerpf(top.z,hip,smoothstep(0.,.28,t))
				# Let the lower corners wrap around the legs, retaining the boot limits below.
				var wrap=smoothstep(.64,.94,t)*smoothstep(.17,.30,absf(v.x))*clampf(braking,0.,.10)
				contact=minf(contact+wrap,hip+wrap)
				for heel:Vector3 in heels:
					if v.y>highest:break
					var fade=2.4*pow(maxf(0.,v.y-heel.y-.16),2)
					if sylvan:
						# Local boot contact; avoid lifting the full panel with one foot.
						var lateral=absf(v.x-heel.x)
						var vertical=absf(v.y-heel.y)
						if lateral<.21 and vertical<.23:
							var load=(1.-smoothstep(.055,.21,lateral))*(1.-smoothstep(.065,.23,vertical))
							contact=minf(contact,lerpf(contact,heel.z-.091,load))
					else:
						contact=minf(contact,heel.z+fade-.155+.23*absf(v.x-heel.x)+.48*absf(v.y-heel.y))
			if t<.27:contact=minf(contact,back-.028)
			
			if t<.67 and not sylvan:
				for seg in arms:
					var a0=seg[0]
					var axis=seg[1]-a0
					var l=clampf(Vector2(v.x-a0.x,v.y-a0.y).dot(Vector2(axis.x,axis.y))/maxf(.0001,axis.x*axis.x+axis.y*axis.y),0.,1.)
					var near=a0+axis*l
					var dist=Vector2(v.x-near.x,v.y-near.y).length()
					if dist<.141:
						var clearance=sqrt(maxf(.0001,seg[2]**2-dist*dist))
						var press=1.-smoothstep(.084,.14,dist)
						var contact_z=lerpf(contact,near.z-clearance,press)
						arm_push=maxf(arm_push,contact-contact_z)
						contact=minf(contact,contact_z)
			v.z=minf(v.z,lerpf(top.z,contact,smoothstep(0.,.074,t)))
			v.z-=.003*(1.+cos(14*a+.3*t))*smoothstep(0.,.24,t)
			if c.pose.selected==5:v=xf*Vector3(width*x,1.52-1.35*t,-.17-.12*t)
			limits.append(lerpf(top.z,contact,smoothstep(0.,.074,t)))
			row.append(v)
		rows.append(row)
	# Carry contact up and across the panel to avoid a hard fold at the elbow.
	if c.pose.selected!=5:
		for j in range(27,0,-1):
			for k in 9:
				rows[j][k].z=minf(rows[j][k].z,rows[j+1][k].z+.033)
		for j in range(1,29):
			for k in range(1,9):rows[j][k].z=minf(rows[j][k].z,rows[j][k-1].z+.06)
			for k in range(7,-1,-1):rows[j][k].z=minf(rows[j][k].z,rows[j][k+1].z+.06)
	# Distribute tension towards the hem. A bent wrist cannot pull
	# the next row back through the hand when the arm sweeps rearward.
	for j in range(1,29):
		for k in 9:
			var z=rows[j-1][k].z
			var lo=rows[j-1][maxi(0,k-1)].z
			var hi=rows[j-1][mini(8,k+1)].z
			rows[j][k].z=minf(rows[j][k].z,minf(z,minf(lo,hi)+.06)+(.023 if sylvan else -.003))
	# Carry a moving contact into the neighbouring rows.
	for step in 2:
		var prior=rows.duplicate(true)
		for j in range(1,28):
			for k in 9:
				var z=(prior[j-1][k].z+prior[j+1][k].z+prior[j][maxi(0,k-1)].z+prior[j][mini(8,k+1)].z)*.25
				rows[j][k].z=lerpf(prior[j][k].z,z,.82 if z<prior[j][k].z else .28)
	# Immediate contact with the sleeve, delayed release toward gravity.
	var fresh=trail.is_empty()
	trail.resize(29*9)
	recoil.resize(29*9)
	for j in 29:
		for k in 9:
			var h=j*9+k
			var z=minf(rows[j][k].z,limits[h])
			if not fresh and j>0 and c.pose.selected!=5:
				# Damped return after contact. Fast near pins, slower at the hem.
				var rate=lerpf(36.,8.,smoothstep(1.,28.,j))
				if sylvan:rate*=.73
				var pos=maxf(trail[h],z-.13)
				var speed=recoil[h]
				for step in steps:
					speed+=((z-pos)*rate*rate-1.75*rate*speed)*tick
					pos+=speed*tick
					if pos>=z:
						pos=z
						speed=0.
						break
				recoil[h]=speed
				z=pos
			trail[h]=z
			rows[j][k].z=z
	if c.pose.selected!=5:
		for k in 9:
			for j in range(27,0,-1):
				rows[j][k].z=minf(rows[j][k].z,rows[j+1][k].z+.036)
			for j in range(2,29):
				rows[j][k].z=minf(rows[j][k].z,rows[j-1][k].z+(.022 if sylvan else .001))
		if not sylvan and not heels.is_empty():
			# Spread the heel load up the back and keep the hem off the ground.
			for k in 9:
				var pin=rows[0][k]
				var reach=pin.z
				for j in range(1,29):reach=minf(reach,rows[j][k].z)
				for j in range(1,29):
					var u=j/28.
					var line=lerpf(pin.z,reach,1.-pow(1.-u,1.58))
					rows[j][k].z=minf(rows[j][k].z,line)
					rows[j][k].y+=u*u*minf(.19,.41*pow(pin.z-reach,2))
	# A rearward sweep consumes length before it pulls the hem.
	if c.pose.selected!=5:
		for k in 9:
			var lift=0.
			for j in range(1,29):
				var dz=rows[j][k].z-rows[j-1][k].z
				lift+=maxf(0.,sqrt(.047*.047+dz*dz)-.049)
				rows[j][k].y+=minf(lift*.35,.068)*smoothstep(.0,12.,j)
	# The moving robe hem rises out of its rest row. Sample its actual height.
	if c.pose.selected!=5 and skirt.size()>=576:
		for j in range(18,29):
			for k in 9:
				var point=rows[j][k]
				for n in range(9,24):
					var r=17
					while r>1 and skirt[(r-1)*32+n].y<point.y:r-=1
					var low=skirt[r*32+n]
					var high=skirt[(r-1)*32+n]
					var p=low.lerp(high,clampf((point.y-low.y)/maxf(.001,high.y-low.y),0.,1.))
					point.z=minf(point.z,p.z-.021+.25*maxf(0.,absf(point.x-p.x)-.04))
				rows[j][k]=point
				trail[j*9+k]=point.z
	simulate(rows,dt,wind)
	fair_panel(rows,limits)
	rows=expand_panel(rows)
	if sylvan and not grounded_wool:
		prepare_contacts(c.parts.BaseTorso,c.parts.SylvanTunic,c.parts.BaseLegs)
		var mid_id=sk.find_bone("Spine_02")
		var middle=space*sk.get_bone_global_pose(mid_id)*sk.get_bone_global_rest(mid_id).affine_inverse()*space.affine_inverse()
		for j in 10:
			for k in 25:
				var x=(k-12)/12.
				var y=1.493-.046*j
				var p=contact_point(j*25+k,Vector3(x*lerpf(.178,.128,smoothstep(0.,4.,j)),y,-.12),Vector3.FORWARD)
				var skin=(middle*p).lerp(xf*p,smoothstep(1.31,1.415,y))
				rows[j][k]=skin.lerp(rows[j][k],smoothstep(4.,14.,j))
		# Carry the fabric from the shoulder blades to the widest seat contact.
		# Let the free section move beyond this line under swing and boot lift.
		var hip_id=sk.find_bone("Hips")
		var pelvis=space*sk.get_bone_global_pose(hip_id)*sk.get_bone_global_rest(hip_id).affine_inverse()*space.affine_inverse()
		for k in 25:
			var x=(k-12)/12.
			var seat=Vector3.ZERO
			for r in 6:
				var q=contact_point(2000+6*k+r,Vector3(.16*x,.82+.035*r,0.),Vector3.FORWARD)
				if q.z<seat.z:seat=q
			if seat.z>=0.:continue
			var start=rows[4][k]
			var end=pelvis*seat
			end.z-=.007
			for j in range(5,29):
				var pt=rows[j][k]
				var u=clampf((start.y-pt.y)/maxf(.12,start.y-end.y),0.,1.)
				var line=lerpf(start.z,end.z,u*(1.55-.55*u))
				var fold=.008*(1.-cos(k*1.047))*u
				var fade=smoothstep(5.,15.,j)
				# Keep solver overshoot out of the waist while allowing the free hem to swing.
				var travel=minf(0.,pt.z-end.z)*fade*smoothstep(9.,19.,j)
				pt.z=line-fold+travel
				rows[j][k]=pt
		# Keep the inner panel fitted. Fan the free sides across the sleeves
		# and carry a retreating elbow under the wool instead of narrowing it.
		for side in [-1,1]:
			var arm=arms[0 if side>0 else 2]
			var axis=arm[1]-arm[0]
			for j in 20:
				var line=rows[j]
				var center_point=line[12]
				var near=arm[0]+axis*clampf((j+.4)/7.,0.,1.)
				var half_width=maxf(span+.027,side*(near.x-center_point.x)+.052)
				half_width=clampf(half_width,span+.027,span+.11)
				var width=lerpf(span,half_width,smoothstep(0.,4.,j))
				var fade=1.-smoothstep(10.,20.,j)
				for n in range(1,13):
					var index=12+side*n
					var pt=line[index]
					var u=n/12.
					var spread=maxf(0.,width-side*(line[12+side*12].x-center_point.x))
					pt.x+=side*spread*u*u*fade
					line[index]=pt
		fit_sleeves(rows,sk,space)
	panel(out,rows,wool)
	# Continuous collarbone-to-nape yoke. Both halves share the back grid.
	var chest=.147 if male else .172
	chest+=.00023*c.zones[int(male)].get("Chest" if male else "Bust",0.)
	# Track the fitted tunic in bind coordinates even during paused animation.
	var yoke_shift=0.
	if not male and not c.female.offsets.is_empty():
		yoke_shift=c.female.garment(Vector3(0,1.44,.164)).y-1.44
	var pin_y=1.435+yoke_shift
	var fitted=sylvan and c.parts.SylvanTunic.visible
	if fitted:prepare_fit(c.parts.SylvanTunic.mesh)
	for side in [-1,1]:
		var inner=[Vector3(.0003,1.463,chest-.028),Vector3(.043,1.488,.118),Vector3(.079,1.526,.075),Vector3(.076,1.554,.029),Vector3(.078,1.56,-.024),Vector3(.068,1.558,-.067),Vector3(.042,1.556,-.094),Vector3(0,1.557,-.092)]
		var outer=[Vector3(.0003,1.369,chest+.032),Vector3(.084,1.382,chest+.018),Vector3(.154,1.415,.139),Vector3(span*.94,1.472,.092),Vector3(span*1.10,1.497,.052),Vector3(span*1.14,1.512,-.010),Vector3(span*1.12,1.513,-.075),Vector3(span,1.52,-.119)]
		var roll=[]
		for j in 8:
			var row=[]
			for k in 13:
				var u=k/12.
				var p=inner[j].lerp(outer[j],u)
				var dome=sin(u*PI)
				p.z+=dome*(.013+.004*sin(4*PI*u))*(1.-smoothstep(1.,4.,j))
				p.y+=dome*(.023+.004*cos(5*PI*u))*smoothstep(.0,3.,j)
				p.x*=side
				if sylvan:
					var fan=smoothstep(0.,2.,j)*(1.-smoothstep(5.,7.,j))
					var flare=1. if side>0 else .34
					var width=lerpf(.48,flare,fan)
					p=inner[j].lerp(outer[j],u*width)
					p.x*=side
					var gather=sin(PI*u)
					var ridge=.5+.5*cos(6.*PI*u+.5*j)
					var fold=(.010+.026*ridge)*gather
					p.y+=fold*smoothstep(1.,3.,j)-.025*fan*flare*u
					p.z+=(fold+.016*flare*u+.016)*(1.-smoothstep(2.,4.,j))
					if j==0:
						p.y=1.467-.053*u
						p.z=chest+.009+.029*u+.009*gather
					if j==1:p.z+=.026*u-.018*(1.-u)
					if j==2:p.z-=.016*(1.-u)
				if fitted and j<=2:
					p.y=maxf(p.y,1.416)+yoke_shift
					var depth=fit_depth(p.x,p.y)
					if depth>.0:
						p.z=depth+.004+.0015*sin(PI*u)*cos(6.*PI*u)
					elif j==0:p.z=fit_depth(0.,1.45+yoke_shift)-.010
				var global_p=xf*p
				var arm=arms[0 if side>0 else 2]
				var shoulder=arm[0].lerp(arm[1],.16)
				var follow=smoothstep(.24,.84,u)*smoothstep(1.,4.,j)
				global_p.y+=clampf(shoulder.y+.115-global_p.y,0.,.094)*follow
				if sylvan and side>0:global_p.y-=.043*u*u*follow
				global_p.z-=clampf(global_p.z-shoulder.z+.065,0.,.09)*follow*smoothstep(4.,7.,j)
				if sylvan and not grounded_wool and j>=3:
					var axis=Vector3(0,1.,(4.5-j)*.78).normalized()
					var key=500+int(side>0)*200+j*13+k
					var contact=contact_point(key,p,axis)
					global_p=xf*(contact+axis*.003*sin(u*PI)*cos(6.*PI*u))
				row.append(global_p)
			roll.append(row)
		var seam=[]
		for k in 13:seam.append(rows[0][12+side*k])
		roll.append(seam)
		for k in 13:
			roll[7][k]=roll[7][k].lerp((roll[6][k]+seam[k])*.5,.61)
			if k>0 and not sylvan:seam[k]=seam[k].lerp((roll[7][k]+rows[1][12+side*k])*.5,.6)
			rows[0][12+side*k]=seam[k]
		if side<0:
			for line in roll:line.reverse()
		if sylvan:
			# Round the shoulder folds and their woven borders together.
			var curved=[]
			for j in 8:
				curved.append(roll[j])
				var mid=[]
				for k in 13:
					mid.append(roll[j][k].cubic_interpolate(roll[j+1][k],roll[maxi(0,j-1)][k],roll[mini(8,j+2)][k],.5))
				curved.append(mid)
			curved.append(roll[8])
			roll=curved
		panel(out,roll,wool)
		if sylvan:
			for stripe in [1,5,9]:
				var ribbon=[]
				for j in 13:
					var k=stripe if side>0 else 12-stripe
					var a=roll[j][k]
					var b=roll[j][k+side]
					var normal=(b-a).cross(roll[j+1][k]-roll[maxi(0,j-1)][k]).normalized()*side
					var lift=normal*(WOOL_THICKNESS+.0018)
					var edge=[]
					for fraction in [-.2,.04,.29,.59,.84,1.08]:
						edge.append(a.lerp(b,fraction)+lift)
					ribbon.append(edge)
				panel(out,ribbon,braid)
			if side>0:
				# Closed turned brass disc, 69 mm across with an integral raised boss.
				var pin=Vector3(0,1.44+yoke_shift,chest+.056+WOOL_THICKNESS)
				var tilt=Basis.IDENTITY
				if fitted:
					var slope=(fit_depth(0.,pin.y-.02)-fit_depth(0.,pin.y+.02))/.04
					tilt=Basis(Vector3.RIGHT,-atan(slope))
					pin.z=fit_depth(0.,pin.y)+.012
					pin+=tilt*Vector3.BACK*WOOL_THICKNESS
				var profile=[Vector2(0,-.006),Vector2(.032,-.006),Vector2(.0345,-.003),Vector2(.0345,.002),Vector2(.032,.005),Vector2(.029,.006),Vector2(.026,.003),Vector2(.023,.004),Vector2(.014,.007),Vector2(.01,.011),Vector2(0,.013)]
				var disc=SurfaceTool.new()
				disc.begin(Mesh.PRIMITIVE_TRIANGLES)
				disc.set_material(gold)
				for i in profile.size():
					var count=1 if profile[i].x==0 else 40
					for k in count:
						var angle=TAU*k/40.
						var radial=Vector3(cos(angle),sin(angle),0)
						disc.add_vertex(floor_point(xf*(pin+tilt*(radial*profile[i].x+Vector3.BACK*profile[i].y))))
				for k in 40:
					var next=(k+1)%40
					for idx in [0,1+k,1+next]:disc.add_index(idx)
					for ring in range(profile.size()-3):
						var start=1+ring*40
						for idx in [k,k+40,next,k+40,next+40,next]:disc.add_index(start+idx)
					var last_ring=1+(profile.size()-3)*40
					for idx in [k,40,next]:disc.add_index(last_ring+idx)
				disc.generate_normals()
				disc.commit(out)
			continue
		# Interlocking trefoils with a central hook.
		for leaf in 3:
			var band=[]
			for j in 19:
				var a=TAU*j/18.
				var turn=(leaf-1)*.85
				var q=Vector2(.014*(1.-cos(a)),.006*sin(a)).rotated(turn)
				var d=Vector2(-cos(a),sin(a)).rotated(turn)*.0023
				var z=chest+.014-.012*sin(turn)*(1.-cos(a))*.5+.002*sin(a*2.)
				var p=Vector3(side*(.009+q.x),pin_y+q.y,z)
				var w=Vector3(side*d.x,d.y,0)
				band.append([xf*(p-w),xf*(p+w)])
			panel(out,band,gold)
		var hook=[]
		for j in 17:
			var a=TAU*j/16.
			var p=Vector3(side*.006,pin_y,chest+.016+.002*sin(a))
			var d=Vector3(cos(a),sin(a),0)
			hook.append([xf*(p+d*.005),xf*(p+d*.009)])
		panel(out,hook,gold)

	if grounded_wool:
		for grid in fabric:
			for line in grid:
				for k in line.size():line[k]=floor_point(line[k])
		var settle=1.-smoothstep(.38,1.25,center.y)
		# A face-up fall traps fabric beneath the torso.
		var exposed=smoothstep(-.42,.48,-xf.basis.z.y)
		var knees=Vector3.ZERO
		var limbs=[]
		for side in ["_L","_R"]:
			var hip=space*sk.get_bone_global_pose(sk.find_bone("UpperLeg"+side)).origin
			var knee=space*sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
			var ankle=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side)).origin
			knees+=.5*knee
			limbs.append([hip,knee,.155])
			limbs.append([knee,ankle,.114])
		# Bridge the bundled tunic between the thighs.
		var hips=(limbs[0][0]+limbs[2][0])*.5
		limbs.append([hips,hips.lerp(knees,.78),.213])
		# Only support the side folds on arms resting near the ground.
		for arm in arms:
			var weight=1.-smoothstep(.23,.38,maxf(arm[0].y,arm[1].y))
			if weight>0.:limbs.append([arm[0],arm[1],.092,weight])
		var along=(knees-center).slide(Vector3.UP).normalized()
		var across=along.cross(Vector3.UP)
		if across.dot(rows[0][24]-rows[0][0])<0.:across=-across
		for j in range(1,29):
			var t=j/28.
			for k in 25:
				var x=(k-12)/12.
				var drape=center+along*1.22*t+across*x*(span+.19*t)
				var crown=1.-smoothstep(.52,1.,absf(x))
				drape.y=.022+crown*lerpf(center.y,.145,smoothstep(.34,1.,t))+.012*cos(16.*x+3.*t)
				for limb in limbs:
					var axis=limb[1]-limb[0]
					var flat=axis.slide(Vector3.UP)
					var u=clampf((drape-limb[0]).dot(flat)/maxf(.00001,flat.length_squared()),0.,1.)
					var near=limb[0]+axis*u
					var dist=(drape-near).slide(Vector3.UP).length()
					drape.y=maxf(drape.y,(limb[3] if limb.size()>3 else 1.)*(near.y+limb[2])*(1.-smoothstep(.04,limb[2]+.095,dist)))
				drape.y=lerpf(.017+.008*absf(x)*cos(13.*x+t),drape.y,exposed)
				rows[j][k]=floor_point(rows[j][k].lerp(drape,settle*smoothstep(0.,.24,t)))
	if sylvan:hang_wool(rows,grounded_wool)
	if sylvan and not male:
		hair_contact.clear()
		for j in [0,2,4,6]:
			for k in [5,9,12,15,19]:hair_contact.append(rows[j][k])
	draw_panel(out)
	fabric.clear()
	mesh=out

var cloth_uv=PackedVector2Array()
var indices=PackedInt32Array()
func draw_panel(out:ArrayMesh):
	var vertices=PackedVector3Array()
	var normals=PackedVector3Array()
	var build=indices.is_empty()
	for grid in fabric:
		var n:int=grid[0].size()
		var base=vertices.size()
		for j in grid.size():
			var line:Array=grid[j]
			var upper:Array=grid[maxi(0,j-1)]
			var lower:Array=grid[mini(j+1,grid.size()-1)]
			for k in n:
				var across:Vector3=line[mini(k+1,n-1)]-line[maxi(k-1,0)]
				var down:Vector3=lower[k]-upper[k]
				vertices.append(line[k])
				if build and sylvan:cloth_uv.append(Vector2(k/12.,j/6.))
				normals.append(down.cross(across).normalized())
				if build and j and k:
					var i=base+j*n+k
					indices.append_array(PackedInt32Array([i-n-1,i-n,i,i-n-1,i,i-1]))
		if base:
			for k in n:
				var seam=base+(grid.size()-1)*n+k
				var pin=k+(0 if base==725 else 12)
				var normal=(normals[pin]+normals[seam]).normalized()
				normals[pin]=normal
				normals[seam]=normal
	if sylvan:
		# Keep the contact surface fixed. Join the offset skin at free edges only.
		var count=vertices.size()
		for k in 13:
			var l=725+k
			var r=946+12-k
			var shared=(normals[l]+normals[r]).normalized()
			normals[l]=shared
			normals[r]=shared
		if build:
			cloth_uv.append_array(cloth_uv.duplicate())
			for i in range(0,indices.size(),3):
				indices.append_array(PackedInt32Array([count+indices[i],count+indices[i+2],count+indices[i+1]]))
			var base=0
			for grid in fabric:
				var width=grid[0].size()
				var end=base+width*(grid.size()-1)
				for j in range(base,end,width):
					for col in [0,width-1]:
						var a=j+col
						var b=a+width
						indices.append_array(PackedInt32Array([a,b,a+count,b,b+count,a+count]))
				if base==0:
					for a in range(end,end+width-1):
						indices.append_array(PackedInt32Array([a,a+1,a+count,a+1,a+1+count,a+count]))
				base=end+width
		for i in count:
			vertices.append(floor_point(vertices[i]-normals[i]*WOOL_THICKNESS))
			normals.append(-normals[i])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	if sylvan:arrays[Mesh.ARRAY_TEX_UV]=cloth_uv
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	out.surface_set_material(out.get_surface_count()-1,wool)

# Smooth the complete panel after motion transfer so no spring boundary remains.
func fair_panel(rows,limits):
	var depth=PackedFloat32Array()
	for row in rows:
		for p in row:depth.append(p.z)
	for radius in [4,3,2,2,1,1]:
		var src=depth.duplicate()
		var d:int=radius*9
		for i in range(d,261-d):
			depth[i]=minf(limits[i],src[i]*.5+(src[i-d]+src[i+d])*.25)
	for j in range(1,29):
		for k in 9:rows[j][k].z=minf(limits[j*9+k],depth[j*9+k])

var pos_grid=PackedVector3Array()
var speeds=PackedVector3Array()
var prev_goal=PackedVector3Array()
var links=[]
func simulate(rows,dt,wind):
	var goals=PackedVector3Array()
	for r in 7:
		for k in 9:goals.append(rows[4+4*r][k])
	if pos_grid.is_empty():
		pos_grid=goals.duplicate()
		prev_goal=goals
		speeds.resize(63)
		for i in 63:
			var k=i%9
			var r=int(i/9)
			var w=.27+.014*r
			if k>0:links.append([i,i-1,w*.25,.00008])
			if r>0:
				links.append([i,i-9,.196,.000015])
				if k>0:links.append([i,i-10,Vector2(w*.25,.196).length(),.0004])
				if k<8:links.append([i,i-8,Vector2(w*.25,.196).length(),.0004])
			if r>1:links.append([i,i-18,.389,.0009/(WOOL_BEND if sylvan else 1.)])
	var sub=maxi(1,ceili(dt*80.))
	var h=dt/sub
	for step in sub:
		var old=pos_grid.duplicate()
		var g=PackedVector3Array()
		for i in 63:
			g.append(prev_goal[i].lerp(goals[i],(step+1.)/sub))
			if i<9:
				pos_grid[i]=g[i]
				continue
			var u=int(i/9)/6.
			var mass=wool_mass if sylvan else 1.
			var a=Vector3(0,-9.81,-wind*75.*u)+(g[i]-pos_grid[i])*(85.-65.*u)/mass
			pos_grid[i]+=speeds[i]*h+a*h*h

		for iteration in (2 if sylvan else 1):
			for l in links.size():
				var edge=links[l]
				var i:int=edge[0]
				var j:int=edge[1]
				var v:Vector3=pos_grid[i]-pos_grid[j]
				var alpha:float=edge[3]*(wool_mass if sylvan else 1.)/(h*h)
				var change:float=(edge[2]-v.length())/((1. if j<9 else 2.)+alpha)

				var correction=v.normalized()*change
				pos_grid[i]+=correction
				if j>=9:pos_grid[j]-=correction
			for i in range(9,63):
				var u=int(i/9)/6.
				var p=pos_grid[i]
				var root=g[i%9]
				p=root+(p-root).limit_length(u*1.18)
				p=g[i]+(p-g[i]).limit_length(.21*u)
				p.z=minf(p.z,g[i].z)
				p.y=maxf(.035,p.y)
				pos_grid[i]=p
		for i in range(9,63):speeds[i]=((pos_grid[i]-old[i])/h).limit_length(5.)*exp((-4.2-1.5*wool_mass if sylvan else -4.5)*h)
	prev_goal=goals
	var original=pos_grid.duplicate()
	for i in 63:pos_grid[i]-=goals[i]
	# Filter displacement across neighboring cells before transferring to the visible fabric.
	for pass_id in 1:
		var src=pos_grid.duplicate()
		for i in range(9,63):
			var k=i%9
			var below=i+9 if i<54 else i
			var avg=(src[i-9]+src[below])*.32+(src[i-mini(k,1)]+src[i+mini(8-k,1)])*.18
			pos_grid[i]=src[i].lerp(avg,.82)

	# Follow the mean lateral lag, preserving panel width across the hem.
	for j in range(5,29):
		var r=mini(5,(j-4)/4)
		var blend=(j-4)*.25-r
		var avg=Vector3.ZERO
		for k in 9:
			var i=r*9+k
			avg+=pos_grid[i].lerp(pos_grid[i+9],blend)/9.
		var t=smoothstep(4.,28.,j)
		for k in 9:
			var i=r*9+k
			var off=pos_grid[i].lerp(pos_grid[i+9],blend)
			var shift=clampf(.93*avg.x+.18*off.x,-.085,.085)*t
			var x=(k-4)*.25
			var end:Vector2=tip[0].lerp(tip[1],(x+1.)*.5)
			var swing=lerpf(lag.x,end.x,t*.76)*(1.-.16*reversal)
			var twist=(tip[1].y-tip[0].y)*1.48*t*(1.-.21*reversal)
			var flare=absf(swing)*t
			var brake=lerpf(lag.y,(tip[0].y+tip[1].y)*.5,t)
			var arm=x*(.29+.05*t)
			shift+=swing*t+arm*(cos(twist)-1.)+.11*x*flare
			if sylvan:shift*=.56*sqrt(2./wool_mass)
			rows[j][k].x+=shift
			var lift=.47*shift*shift+.17*flare*x*x+.16*brake*brake
			rows[j][k].y+=lift+x*.16*swing*t+(avg.y*.32+off.y*.12)*t
			var spin=arm*sin(twist)
			var clearance=(.25*absf(shift)+.18*absf(spin))*(1.-.28*reversal)
			var push=(.65*avg.z+.28*off.z+brake)*t+spin
			rows[j][k].z+=minf(.15*t,push)-clearance+braking*t*t*(.82+.5*x*x)
	pos_grid=original

# Project the final render strips AFTER yoke stitching, interpolation and pleats.
# A free edge can fold or drag on the floor, but cannot exceed its cut length.
const WOOL_LENGTH=1.367
func hang_wool(rows,fallen):
	var step=(WOOL_LENGTH-.00001)/28.
	if fallen:
		# Relax sharp changes between contact patches before limiting length.
		# Keep the stitched shoulder fixed and retain clearance over limbs.
		for iteration in 3:
			var prior=rows.duplicate(true)
			for j in range(2,29):
				for k in 25:
					var left=maxi(0,k-1)
					var right=mini(24,k+1)
					var mean=(prior[j][left]+prior[j][right])*.5
					if j<28:mean=mean*.5+(prior[j-1][k]+prior[j+1][k])*.25
					var point=prior[j][k].lerp(mean,.68)
					point.y=maxf(point.y,prior[j][k].y-.001)
					rows[j][k]=point
		for j in range(1,29):
			for k in 25:
				var pin=rows[j-1][k]
				rows[j][k]=pin+(rows[j][k]-pin).limit_length(step)
		return
	for k in 25:
		var path=PackedVector3Array()
		for row in rows:path.append(row[k])
		var index=1
		var point=path[0]
		for j in range(1,29):
			# Follow the contact envelope by arc length. Skip only samples
			# inside this segment's radius; retain the next boot/hip contact.
			while index<29 and point.distance_squared_to(path[index])<step*step:
				index+=1
			if index==29:
				point.y=maxf(.035,point.y-step)
			else:
				var axis=(path[index]-path[index-1]).normalized()
				var delta=path[index-1]-point
				var dot=delta.dot(axis)
				point+=delta+axis*(sqrt(maxf(0.,step*step-delta.length_squared()+dot*dot))-dot)
			rows[j][k]=point


	# Couple adjacent strips at the free edge, then enforce the segment
	# limit again so the smoothing cannot add length.
	for pass_id in 2:
		for j in range(3,29):
			var line=rows[j].duplicate()
			for k in 25:
				var mean=(line[maxi(0,k-2)]+line[mini(24,k+2)])*.5
				var prev=rows[j-1][k]
				var point=line[k]
				var offset=(mean-point)*(.65*smoothstep(3.,21.,j))
				offset.x=0.
				offset.z*=.20
				var direction=(point+offset-prev).normalized()
				point=prev+direction*step
				point.y=maxf(.035,point.y)
				rows[j][k]=point

func expand_panel(rows):
	var result=[]
	for j in 29:
		var line=[]
		var row=rows[j]
		var t=j/28.
		var drift=(row[4].x-rows[0][4].x)*9.
		for k in 25:
			var i=mini(7,k/3)
			var p:Vector3=row[i].cubic_interpolate(row[i+1],row[maxi(0,i-1)],row[mini(8,i+2)],(k-3*i)/3.)
			var phase=k*1.047+drift+.55*sin(t*4.+k*.267)
			if sylvan:
				# Keep the inner fold against the collision envelope. The valleys
				# open with vertical slack and flatten where the solver pulls taut.
				var rise=rows[maxi(0,j-1)][i].y-row[i].y
				var slack=1.-smoothstep(.038,.054,rise)
				var angle=1.34*k+drift*.41+.32*sin(4.*t+.7*k)
				var pleat=.5+.5*cos(angle)
				var depth=(.017+.029*t+.011*slack)*smoothstep(.01,.31,t)
				p.z-=depth*pleat
				p.y+=.009*pleat*t*t
			else:
				p.z-=(.004+.007*t)*(1.+cos(phase))*smoothstep(.05,.58,t)
			line.append(p)
		result.append(line)
	return result

var initialized=false
var previous=Transform3D.IDENTITY
var old_velocity=Vector3.ZERO
var lag=Vector2.ZERO
var response=Vector2.ZERO

var tip=[Vector2.ZERO,Vector2.ZERO]
var tip_speed=[Vector2.ZERO,Vector2.ZERO]

var turn_arc=0.
var reversal=0.
var braking=0.
var brake_speed=0.
