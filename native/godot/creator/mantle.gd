extends MeshInstance3D
# Whole back panel, rolled shoulder returns and a two-pin front closure.
var travel=false
var shoulder_depth=PackedFloat32Array()
var shoulder_speed=PackedFloat32Array()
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
	for m in [wool,gold]:
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.91
	wool.albedo_color=Color("29261f")
	gold.metallic=.52
	gold.roughness=.32
	gold.albedo_color=Color("d49b44")
var fabric=[]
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
			st.add_vertex(rows[j][k])
			if j and k:
				var i=j*n+k
				for x in [i-n-1,i-n,i,i-n-1,i,i-1]:st.add_index(x)
	st.generate_normals()
	st.commit(out)
func update(c,dt,skirt):
	if not visible:
		shoulder_depth.clear()
		last=Vector3.ZERO
		trail.clear()
		return
	var sk=c.parts.Head.get_parent()
	var space=c.actor.global_transform.affine_inverse()*sk.global_transform
	var id=sk.find_bone("Spine_03")
	var xf=space*sk.get_bone_global_pose(id)*sk.get_bone_global_rest(id).affine_inverse()*space.affine_inverse()
	var center=xf*Vector3(0,1.52,-.13)
	var male=c.body_select.selected==1
	var heavy=male or travel
	var span=(.232 if male else .214)+.031*c.zones[int(male)].get("Shoulders" if male else "Shoulder Width",0)*.01
	var wind=[.016,.0,.018,.038,.064,.0][c.pose.selected]
	if last==Vector3.ZERO or previous_body!=int(male) or center.distance_to(last)>.25 or c.pose.selected==5:
		last=center
		previous_body=int(male)
		velocity=Vector3.ZERO
		drag=Vector3.ZERO
		trail.clear()
		recoil.clear()
		shoulder_depth.clear()
	var steps=clampi(ceili(dt*100.),1,12)
	var tick=clampf(dt,0.,.12)/steps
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
	var heels=[]
	if heavy and skirt.is_empty():
		for side in ["_L","_R"]:
			var ankle=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side)).origin
			var knee=space*sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
			var foot=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side))*sk.get_bone_global_rest(sk.find_bone("Ankle"+side)).affine_inverse()*space.affine_inverse()
			for z in [-.076,.04,.19]:heels.append(foot*Vector3(.114 if side=="_L" else -.114,.01,z))
			for m in 6:heels.append(ankle.lerp(knee,m*.2))
	var limits=PackedFloat32Array()
	var rows=[]
	for j in 29:
		var t=j/28.
		var row=[]
		for k in 41:
			var x=(k-20)/20.
			var a=x*PI*.5
			var width=span+.026*sin(t*PI)+.098*t
			var top=xf*Vector3(span*x,1.501+.019*x*x,-.155+.036*x*x)
			var v=top+Vector3((width-span)*x,-1.367*t,-.011*t-.08*wind*t+.009*t*sin(5.*PI*x+.7*t))
			v+=drag*t*t*.55
			v.y+=t*t*(.48*drag.z*drag.z+.028*x*x+.009*cos(6*PI*x))
			v.z+=.052*t*x*x
			# Keep upper contact relative to the tilted back, then transition to the pelvis.
			var spine=xf*Vector3(span*x,1.501-1.367*t,-.153+.045*x*x)
			# Project onto the back at the cloth vertex height, accounting for forward lean.
			var slope=xf.basis.y.z/maxf(.45,xf.basis.y.y)
			var back=spine.z+(v.y-spine.y)*slope-.018-.014*x*x
			var contact=lerpf(minf(back,lerpf(top.z,-.124+.025*x*x,smoothstep(0.,.21,t))),-.158+.049*x*x,smoothstep(.12,.35,t))
			if not skirt.is_empty() and v.y<1.13:
				var r=clampi(roundi((1.095-v.y)/.057),0,17)
				for n in range(10,23):
					var p=skirt[r*32+n]
					contact=minf(contact,p.z-.012-.011*smoothstep(.55,1.,t)+absf(p.x-v.x)*.33)
			if heavy:
				if skirt.is_empty():
					var hip=-.211+.045*x*x
					if travel:hip=lerpf(top.z,hip,smoothstep(0.,.28,t))
					contact=minf(contact,hip)
					for heel in heels:
						var fade=2.4*pow(maxf(0.,v.y-heel.y-.16),2) if travel else 0.
						contact=minf(contact,heel.z+fade-.155+.23*absf(v.x-heel.x)+.48*absf(v.y-heel.y))
				if t<.27:contact=minf(contact,back-.028)
			if t<.67:
				for seg in arms:
					var a0=seg[0]
					var axis=seg[1]-a0
					var l=clampf(Vector2(v.x-a0.x,v.y-a0.y).dot(Vector2(axis.x,axis.y))/maxf(.0001,axis.x*axis.x+axis.y*axis.y),0.,1.)
					var near=a0+axis*l
					var dist=Vector2(v.x-near.x,v.y-near.y).length()
					if dist<.141:
						var clearance=sqrt(maxf(.0001,seg[2]*seg[2]-dist*dist))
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
	# Carry contact up and across the male panel to avoid a hard fold at the elbow.
	if heavy and c.pose.selected!=5:
		for j in range(27,0,-1):
			for k in 41:
				rows[j][k].z=minf(rows[j][k].z,rows[j+1][k].z+.033)
		for j in range(1,29):
			for k in range(1,41):rows[j][k].z=minf(rows[j][k].z,rows[j][k-1].z+.012)
			for k in range(39,-1,-1):rows[j][k].z=minf(rows[j][k].z,rows[j][k+1].z+.012)
	# Distribute tension towards the hem. A bent wrist cannot pull
	# the next row back through the hand when the arm sweeps rearward.
	for j in range(1,29):
		for k in 41:
			var z=rows[j-1][k].z
			var lo=rows[j-1][maxi(0,k-1)].z
			var hi=rows[j-1][mini(40,k+1)].z
			rows[j][k].z=minf(rows[j][k].z,minf(z,minf(lo,hi)+.012)+(-.003 if heavy else .008))
	# Carry a moving contact into the neighbouring rows.
	for step in 4:
		var prior=rows.duplicate(true)
		for j in range(1,28):
			for k in 41:
				var z=(prior[j-1][k].z+prior[j+1][k].z+prior[j][maxi(0,k-1)].z+prior[j][mini(40,k+1)].z)*.25
				rows[j][k].z=lerpf(prior[j][k].z,z,.82 if z<prior[j][k].z else .28)
	# Immediate contact with the sleeve, delayed release toward gravity.
	var fresh=trail.is_empty()
	trail.resize(29*41)
	recoil.resize(29*41)
	for j in 29:
		for k in 41:
			var h=j*41+k
			var z=minf(rows[j][k].z,limits[h])
			if not fresh and j>0 and c.pose.selected!=5:
				# Damped return after contact. Fast near pins, slower at the hem.
				var rate=lerpf(36.,8. if heavy else 12.,smoothstep(1.,28.,j))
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
	if heavy and c.pose.selected!=5:
		for k in 41:
			for j in range(27,0,-1):
				rows[j][k].z=minf(rows[j][k].z,rows[j+1][k].z+.036)
			for j in range(2,29):
				rows[j][k].z=minf(rows[j][k].z,rows[j-1][k].z+.001)
		if not heels.is_empty():
			# Spread the heel load up the back and keep the hem off the ground.
			for k in 41:
				var pin=rows[0][k]
				var reach=pin.z
				for j in range(1,29):reach=minf(reach,rows[j][k].z)
				for j in range(1,29):
					var u=j/28.
					var line=lerpf(pin.z,reach,1.-pow(1.-u,1.58))
					rows[j][k].z=minf(rows[j][k].z,line)
					rows[j][k].y+=u*u*minf(.19,.41*pow(pin.z-reach,2))
	if travel and c.pose.selected!=5:
		solve_shoulders(rows,limits,steps,tick)
	else:
		shoulder_depth.clear()
	# A rearward sweep consumes length before it pulls the hem.
	if c.pose.selected!=5:
		for k in 41:
			var lift=0.
			for j in range(1,29):
				var dz=rows[j][k].z-rows[j-1][k].z
				lift+=maxf(0.,sqrt(.047*.047+dz*dz)-.049)
				rows[j][k].y+=minf(lift*.35,.068)*smoothstep(.0,12.,j)
	# The moving robe hem rises out of its rest row. Sample its actual height.
	if c.pose.selected!=5 and skirt.size()>=576:
		for j in range(18,29):
			for k in 41:
				var point=rows[j][k]
				for n in range(9,24):
					var r=17
					while r>1 and skirt[(r-1)*32+n].y<point.y:r-=1
					var low=skirt[r*32+n]
					var high=skirt[(r-1)*32+n]
					var p=low.lerp(high,clampf((point.y-low.y)/maxf(.001,high.y-low.y),0.,1.))
					point.z=minf(point.z,p.z-.021+.25*maxf(0.,absf(point.x-p.x)-.04))
				rows[j][k]=point
				trail[j*41+k]=point.z
	panel(out,rows,wool)
	# Continuous collarbone-to-nape yoke. Both halves share the back grid.
	var chest=.147 if male else .172
	chest+=.00023*c.zones[int(male)].get("Chest" if male else "Bust",0.)
	var pin_y=1.435
	for side in [-1,1]:
		var inner=[Vector3(.0003,1.463,chest-.028),Vector3(.043,1.488,.118),Vector3(.079,1.526,.075),Vector3(.076,1.554,.029),Vector3(.078,1.56,-.024),Vector3(.068,1.558,-.067),Vector3(.042,1.556,-.094),Vector3(0,1.557,-.092)]
		var outer=[Vector3(.0003,1.369,chest+.032),Vector3(.084,1.382,chest+.018),Vector3(.154,1.415,.139),Vector3(span*.94,1.472,.092),Vector3(span*1.10,1.497,.052),Vector3(span*1.14,1.512,-.010),Vector3(span*1.12,1.513,-.075),Vector3(span,1.52,-.119)]
		var roll=[]
		for j in 8:
			var row=[]
			for k in 21:
				var u=k/20.
				var p=inner[j].lerp(outer[j],u)
				var dome=sin(u*PI)
				p.z+=dome*(.013+.004*sin(4*PI*u))*(1.-smoothstep(1.,4.,j))
				p.y+=dome*(.023+.004*cos(5*PI*u))*smoothstep(.0,3.,j)
				p.x*=side
				var global_p=xf*p
				var arm=arms[0 if side>0 else 2]
				var shoulder=arm[0].lerp(arm[1],.16)
				var follow=smoothstep(.24,.84,u)*smoothstep(1.,4.,j)
				global_p.y+=clampf(shoulder.y+.115-global_p.y,0.,.094)*follow
				global_p.z-=clampf(global_p.z-shoulder.z+.065,0.,.09)*follow*smoothstep(4.,7.,j)
				row.append(global_p)
			roll.append(row)
		var seam=[]
		for k in 21:seam.append(rows[0][20+side*k])
		roll.append(seam)
		for k in 21:
			roll[7][k]=roll[7][k].lerp((roll[6][k]+seam[k])*.5,.61)
			if k>0:seam[k]=seam[k].lerp((roll[7][k]+rows[1][20+side*k])*.5,.6)
			rows[0][20+side*k]=seam[k]
		if side<0:
			for line in roll:line.reverse()
		panel(out,roll,wool)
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
	# Weld the back and both returns before generating shading normals.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(wool)
	for grid in fabric:
		for j in range(1,grid.size()):
			for k in range(1,grid[j].size()):
				for p in [grid[j-1][k-1],grid[j-1][k],grid[j][k],grid[j-1][k-1],grid[j][k],grid[j][k-1]]:
					st.add_vertex(p)
	st.index()
	st.generate_normals()
	st.commit(out)
	fabric.clear()
	mesh=out












# Damped depth springs between the pinned yoke and moving lower panel.
# Project the upper sheet against local contacts after each tension pass.
func solve_shoulders(rows,limits,steps,tick):
	const END=15
	# Round the moving boundary of the spring patch without pushing into the heel.
	for iteration in 8:
		for j in range(24,6,-1):
			for k in 41:
				var mean=(rows[j-3][k].z+rows[j+3][k].z)*.5
				rows[j][k].z=minf(limits[j*41+k],lerpf(rows[j][k].z,mean,.61))
	var fresh=shoulder_depth.is_empty()
	shoulder_depth.resize((END+1)*41)
	shoulder_speed.resize(shoulder_depth.size())
	for k in 41:
		shoulder_depth[k]=rows[0][k].z
		shoulder_depth[END*41+k]=rows[END][k].z
		if fresh:
			for j in range(1,END):
				shoulder_depth[j*41+k]=lerpf(rows[0][k].z,rows[END][k].z,float(j)/END)
				shoulder_speed[j*41+k]=0.
	for step in steps:
		var previous=shoulder_depth.duplicate()
		for h in range(41,END*41):
			var j=h/41
			var k=h%41
			var u=float(j)/END
			var target=lerpf(rows[0][k].z,rows[END][k].z,1.-pow(1.-u,1.32))
			shoulder_depth[h]+=(shoulder_speed[h]+(target-previous[h])*150.*tick)*tick
		for iteration in 5:
			for h in range(41,END*41):
				var k=h%41
				var z=(shoulder_depth[h-41]+shoulder_depth[h+41])*.5
				if k>0 and k<40:z=lerpf(z,(shoulder_depth[h-1]+shoulder_depth[h+1])*.5,.22)
				shoulder_depth[h]=minf(limits[h],lerpf(shoulder_depth[h],z,.78))
		for h in range(41,END*41):
			shoulder_speed[h]=clampf((shoulder_depth[h]-previous[h])/maxf(tick,.001),-2.,2.)*exp(-18.*tick)
	for h in range(41,END*41):rows[h/41][h%41].z=shoulder_depth[h]
	for iteration in 5:
		for j in range(END-5,END+6):
			for k in 41:
				var mean=(rows[j-2][k].z+rows[j+2][k].z)*.5
				rows[j][k].z=minf(limits[j*41+k],lerpf(rows[j][k].z,mean,.65))
