extends RefCounted
var cloth=MeshInstance3D.new()
var linen
var border
var combat
var running
var phase
var wizard
var male
var space
var sweeps
var skirt=PackedVector3Array()
var trim
var motion
var shader
var plaid=StandardMaterial3D.new()
var tartan=false
var plaid_top
func yarn(i):
	var x=i%64
	if x<10 or abs(x-37)<2 or abs(x-17)<1 or abs(x-57)<1:return Color("070f18")
	return Color("006756") if i<64 else Color("223769")
func weave():
	var tile=Image.create(128,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			tile.set_pixel(x,y,yarn(x).lerp(yarn(y),.21 if (x+y)%4<2 else .79))
	tile.generate_mipmaps()
	plaid.albedo_texture=ImageTexture.create_from_image(tile)
	plaid.cull_mode=BaseMaterial3D.CULL_DISABLED
	plaid.roughness=.96
# Enabled only by the fixed-size, fixed-loadout battlefield preview.
var preview_cache=false
var cycles={}
var previous_cycle=""
var transition=0.
var active_mesh
var belt=StandardMaterial3D.new()
func _init(c):
	c.actor.add_child(cloth)
	belt.albedo_color=Color("43281b")
	belt.cull_mode=BaseMaterial3D.CULL_DISABLED
func update(c,delta,cached_skirt=null):
	var key=c.gear.get("Torso","")
	cloth.visible=key in ["LinenDress","WizardRobe"]
	if not cloth.visible:
		springs.clear()
		return
	if not sweeps:
		sweeps=JSON.parse_string(FileAccess.get_file_as_string("res://creator/cloth_motion.json"))
	if bodice!=c.parts[key]:
		bodice=c.parts[key]
		wizard=key=="WizardRobe"
		male=c.body_select.selected==1
		linen=c.surfaces[key+".Sage"][0]
		border=c.surfaces[key+".Selvedge"][0]
		trim=c.parts.ArcaneMantle.gold if wizard else c.surfaces[key+".Bronze"][0]
		active_mesh=null
		springs.clear()
	tartan=not wizard and c.tartan_button.button_pressed
	if tartan and not plaid.albedo_texture:weave()
	if active_mesh!=bodice.mesh:
		active_mesh=bodice.mesh
		prepare_sleeves()
	if not wizard:
		if tartan and not plaid_top:
			plaid_top=ShaderMaterial.new()
			plaid_top.shader=shader
			plaid_top.set_shader_parameter("cut_pattern",cut_pattern(0))
			plaid_top.set_shader_parameter("checked",true)
			plaid_top.set_shader_parameter("weave_map",plaid.albedo_texture)
			plaid_top.set_shader_parameter("displacement",motion)
		if tartan:plaid_top.set_shader_parameter("to_actor",c.actor.global_transform.affine_inverse()*bodice.get_parent().global_transform)
		if bodice.get_surface_override_material(0)!=(plaid_top if tartan else null):
			bodice.set_surface_override_material(0,plaid_top if tartan else null)
	var sk=bodice.get_parent()
	space=c.actor.global_transform.affine_inverse()*sk.global_transform
	boots=c.parts.get(c.gear.get("Boots",""),c.parts.Feet)
	var mode=c.pose.selected
	combat=mode==0
	running=mode in [3,4]
	phase=fposmod(c.player.current_animation_position/maxf(.001,c.player.current_animation_length),1.)
	if cached_skirt!=null:
		skirt=cached_skirt
		pose_sleeves()
		return
	var frame_key=""
	if preview_cache and not wizard:
		var cycle="%s/%s/%s/%s/%s"%[key,male,tartan,c.dress_slits,mode]
		if cycle!=previous_cycle:
			transition=.16
			previous_cycle=cycle
			springs.clear()
		transition-=delta
		if transition<=0.:
			var count=clampi(roundi(c.player.current_animation_length*36.),18,64)
			frame_key=cycle+"/"+str(roundi(phase*count)%count)
			if cycles.has(frame_key):
				var saved=cycles[frame_key]
				cloth.mesh=saved[0]
				skirt=saved[1]
				pose_sleeves()
				return
	var samples=sweeps[1 if combat else 0]
	var t=[226.+40.*phase,16.,49.+25.*phase,158.+17.*phase,158.+17.*phase,16.][mode]/30.
	var i=1
	while i<samples.size()-1 and samples[i][0]<t:i+=1
	var weight=inverse_lerp(samples[i-1][0],samples[i][0],t)
	var points=PackedVector3Array()
	for j in 576:
		var a=samples[i-1][1][j]
		var b=samples[i][1][j]
		points.append(Vector3(a[0],a[2],-a[1]).lerp(Vector3(b[0],b[2],-b[1]),weight)*.01)
	if mode in [1,5]:
		for j in 576:
			var u0=(j/32)/17.
			var ang=TAU*(j%32)/32.
			var fold=.009*u0*cos(9.*ang+u0)
			var width=.15+.068*smoothstep(0.,.23,u0)+.049*u0
			var depth=.122+.063*smoothstep(0.,.23,u0)+.045*u0
			points[j]=Vector3((width+fold)*sin(ang),1.094-.953*u0,-.016+(depth+fold)*cos(ang))
	dt=clampf(delta,0.,.05)
	animate_fabric(points)
	var waist=surface_points(bodice)
	var avg=Vector3.ZERO
	for v in waist:avg+=v
	avg/=maxi(1,waist.size())
	var center=Vector3.ZERO
	for j in 32:center+=points[j]/32.
	var shift=avg-center
	var proportions=c.zones[int(male)]
	var hips=.001*proportions.get("Hips" if male else "Hip Width",0.)+.00055*proportions.get("Frame",0.)
	if mode==5:
		var hip=sk.find_bone("Hips")
		var xf=space*sk.get_bone_global_pose(hip)*sk.get_bone_global_rest(hip).affine_inverse()*space.affine_inverse()
		for j in points.size():points[j]=xf*points[j]
	else:
		for j in points.size():
			var row=j/32
			var angle=TAU*(j%32)/32.
			var u=row/17.
			var n=Vector3(sin(angle),0,cos(angle))
			if wizard:
				points[j]+=n*(.038*u+.014*u*cos(10*angle+.6*u)+.008*u*sin(15*angle))*smoothstep(.15,.56,u)
			points[j]+=n*hips*.19*(1.-smoothstep(.2,.65,u))
			if male:points[j]+=n*(.012-.029*smoothstep(.0,.15,u))*(1.-smoothstep(.25,.5,u))
			points[j]+=Vector3(shift.x,shift.y,shift.z).limit_length(.16)*(1.-smoothstep(.0,.35,u))
		fit(points)
	# Blend standing profile into the animated contact envelope.
	if mode in [1,5]:
		var bone=sk.find_bone("Hips")
		var frame=space*sk.get_bone_global_pose(bone)*sk.get_bone_global_rest(bone).affine_inverse()*space.affine_inverse() if mode==5 else Transform3D(Basis.IDENTITY,shift)
		var inv=frame.affine_inverse()
		for j in range(32,320):
			var p=inv*points[j]
			var front=cos(TAU*(j%32)/32.)
			var row=j/32
			var z=(.109+(.006 if male else .0)+.00047*row*row)*front
			p.z=lerpf(p.z,z,smoothstep(.12,.85,front)*(1.-smoothstep(5.,10.,row)))
			points[j]=frame*p
	if wizard:
		for j in range(32,576):
			var angle=TAU*(j%32)/32.
			var u=(j/32)/17.
			var ridge=.010+.016*u
			points[j]+=Vector3(sin(angle),0,cos(angle))*ridge*(.55+.88*cos(9.*angle+.62*u)+.23*sin(5.*angle))*smoothstep(.13,.38,u)
			points[j].y-=.025*u*u
	if mode==1:
		for col in 32:
			for row in range(6,14):
				var idx=row*32+col
				var t0=(row-5.)/9.
				var straight=points[160+col].lerp(points[448+col],t0)
				points[idx].z=lerpf(points[idx].z,straight.z,.85)
	if male and wizard and mode in [2,3,4]:
		# Constrain both faces after pleating, including the top of each boot.
		var legs=[]
		for side in ["_L","_R"]:
			var ankle=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side)).origin
			var knee=space*sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
			var foot=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side))*sk.get_bone_global_rest(sk.find_bone("Ankle"+side)).affine_inverse()*space.affine_inverse()
			legs.append(foot*Vector3(.114 if side=="_L" else -.114,.025,.104))
			for h in 7:legs.append(ankle.lerp(knee,h/6.))
		for idx in range(192,576):
			var v=points[idx]
			var facing=cos(TAU*(idx%32)/32.)
			var direction=signf(facing)
			var bound=v.z*direction
			for leg in legs:
				bound=maxf(bound,leg.z*direction+.161-.24*absf(leg.x-v.x)-.44*absf(leg.y-v.y))
			points[idx].z=lerpf(v.z,direction*bound,smoothstep(.02,.53,absf(facing)))
		# Spread knee contact up the thigh without flattening the folds below.
		for j in range(15,3,-1):
			for col in 32:
				var idx=j*32+col
				var direction=signf(cos(TAU*col/32.))
				points[idx].z+=direction*maxf(.0,(points[idx+32].z-points[idx].z)*direction-.072)
	var split=key=="LinenDress" and c.dress_slits
	if split:
		# Duplicate each side seam below the knee. The top vertex stays shared.
		for h in [8,24]:
			for row in range(11,18):
				var idx=row*32+h
				var v=points[idx]
				var t0=(row-10.)/7.
				var gap=minf(.79*minf(v.distance_to(points[idx-1]),v.distance_to(points[idx+1])),t0*(.007+(.073 if combat else (.046 if running else (.024 if mode==2 else 0.)))))
				var dir=(points[idx+1]-points[idx-1]).normalized()
				points[idx]=v-dir*gap
				points.append(v+dir*gap)
				points.append(v-Vector3(signf(v.x)*.063,0,0))
	var mesh=ArrayMesh.new()
	for section in 2:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material((plaid if tartan else linen) if section==0 else border)
		for idx in points.size():
			var row=idx/32 if idx<576 else 11+((idx-576)%14)/2
			var col=idx%32 if idx<576 else (8 if idx<590 else 24)
			st.set_uv(Vector2(col*8./32.,row*.352))
			st.add_vertex(points[idx])
		if tartan:
			for row in 18:
				st.set_uv(Vector2(8.,row*.352))
				st.add_vertex(points[row*32])
		for j in (range(16) if section==0 else [16]):
			for h in 32:
				var a=j*32+h
				var b=j*32+(h+1)%32
				var below=a+32
				var far=b+32
				if tartan and h==31:
					b=points.size()+j
					far=b+1
				if split and h in [8,24] and j>=10:
					below=576+(14 if h==24 else 0)+2*(j-10)
					if j>10:a=below-2
				for k in [a,b,far,a,far,below]:st.add_index(k)
		st.generate_normals()
		st.commit(mesh)
	if split:
		# Deep inverted pleat keeps the hidden leg mesh from showing daylight.
		var lining=SurfaceTool.new()
		lining.begin(Mesh.PRIMITIVE_TRIANGLES)
		lining.set_material(border)
		for h in [8,24]:
			var top=points[320+h]
			var left=top
			var right=top
			for j in 7:
				var b=576+(14 if h==24 else 0)+2*j
				var l=points[352+j*32+h]
				var r=points[b]
				var mid=points[b+1]
				for q in [left,l,mid,right,mid,r]:lining.add_vertex(q)
				if j>0:
					for q in [left,mid,top,right,top,mid]:lining.add_vertex(q)
				top=mid
				left=l
				right=r
		lining.generate_normals()
		lining.commit(mesh)
	sash(mesh,points,waist)
	cloth.mesh=mesh
	skirt=points
	if frame_key!="":cycles[frame_key]=[mesh,points]
var boots
func skirt_point(p,row,col):
	var j=mini(16,int(row))
	var c=int(col)
	var i=j*32+c
	return p[i].lerp(p[i+1],col-c).lerp(p[i+32].lerp(p[i+33],col-c),row-j)
func hang(p,offsets,s):
	var strip=PackedVector3Array()
	var triangles=[]
	for bin in 48:triangles.append([])
	for r in 11:
		for c in range(-3,7):
			var a=r*32+posmod(c,32)
			var b=r*32+posmod(c+1,32)
			for tri in [[p[a],p[b],p[b+32]],[p[a],p[b+32],p[a+32]]]:
				var box=AABB(tri[0],Vector3.ZERO).expand(tri[1]).expand(tri[2])
				tri.append(Rect2(box.position.x,box.position.y,box.size.x,box.size.y).grow(.0001))
				for bin in range(clampi(int(tri[3].position.y*32.),0,47),clampi(int(tri[3].end.y*32.),0,47)+1):triangles[bin].append(tri)
	var origin=skirt_point(p,.18,2.35)+Vector3(.012,0,.023+offsets[2])
	for j in 25:
		var u=j/24.
		for h in 7:
			var v=h/6.-.5
			var x=origin.x+s*(.012+.021*smoothstep(0.,.85,u))+v*.046+tail_lag.x*.48*u*u
			var y=origin.y-u*(.365+s*.038)+.027*absf(v)*pow(u,18)
			var depth=-1.
			for tri in triangles[clampi(int(y*32.),0,47)]:
				if not tri[3].has_point(Vector2(x,y)):continue
				var hit=Geometry3D.ray_intersects_triangle(Vector3(x,y,.85),Vector3.FORWARD,tri[0],tri[1],tri[2])
				if hit!=null:depth=maxf(depth,hit.z)
			var root_z=origin.z-.42*(x-origin.x)
			if depth<0:depth=root_z-.013
			var z=maxf(depth+.009,lerpf(root_z,depth+.013,smoothstep(0.,.3,u)))
			strip.append(Vector3(x,y,z+.002*cos(5*v)+.003*s+maxf(0.,tail_lag.z)*.32*u*u))
	var contact=strip.duplicate()
	for step in 4:
		var last=strip.duplicate()
		for i in range(7,168):
			strip[i].z=maxf(contact[i].z-.002,.5*last[i].z+.25*(last[i-7].z+last[i+7].z))
	return strip
func sash(mesh,p,torso):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(border)
	if wizard:st.set_material(belt)
	var offsets=[]
	for c in 32:
		var n=Vector3(sin(TAU*c/32.),0,cos(TAU*c/32.))
		var up=(p[c]-p[c+32]).normalized()
		var tang=Vector3(n.z,0,-n.x)
		var extra=0.
		for v in torso:
			var delta=v-p[c]
			var h=delta.dot(up)
			if h<-.065 or h>.108:continue
			extra=maxf(extra,delta.dot(n)+.001-absf(delta.dot(tang))*.07-maxf(h-.044,0)*.35)
		offsets.append(minf(extra,.09))
	for j in 5:
		for c in 32:
			var v=p[c]
			var n=Vector3(sin(TAU*c/32.),0,cos(TAU*c/32.))
			var vertical=(p[c]-p[c+32]).normalized()
			var push=.004+.6*offsets[c]+.2*(offsets[(c+31)%32]+offsets[(c+1)%32])
			st.add_vertex(v+vertical*(.045-j*.016)+n*(.011+.003*sin(PI*j/4)+push*(1.-.17*j)))
			if j:
				var a=(j-1)*32+c
				var b=(j-1)*32+(c+1)%32
				for k in [a,b,b+32,a,b+32,a+32]:st.add_index(k)
	if wizard:
		st.generate_normals()
		st.commit(mesh)
		var metal=SurfaceTool.new()
		metal.begin(Mesh.PRIMITIVE_TRIANGLES)
		metal.set_material(trim)
		var buckle=mesh.surface_get_arrays(2)[0]
		for row in [1,3]:
			for i in range(-1,2):
				var k=row*32+posmod(i,32)
				var pos=buckle[k]
				var dx=Vector3(.005,0,0)
				var dy=Vector3(0,.005,0)
				pos.z+=.009
				for other in ([k+32] if row==1 and i!=0 else [])+([k+1 if i==0 else row*32] if i<1 else []):
					var dest=buckle[other]+Vector3(0,0,.009)
					if other==k+32:dest=buckle[k+64]+Vector3(0,0,.009)
					var d=dx if other==k+32 else dy
					for p2 in [pos-d,pos+d,dest+d,pos-d,dest+d,dest-d]:metal.add_vertex(p2)
		metal.generate_normals()
		metal.commit(mesh)
		return
	var base=160
	for s in [-1,1,0]:
		var strip=hang(p,offsets,s) if s!=0 else []
		var count=6 if s==0 else 24
		for j in count+1:
			var u=float(j)/count
			for h in 7:
				var v=h/6.-.5
				if j and h:
					var i=base+j*7+h
					for a in [i-8,i-7,i,i-8,i,i-1]:st.add_index(a)
				if s!=0:
					st.add_vertex(strip[j*7+h])
					continue
				var col=2.35+v*(2.35-.32*sin(u*PI))+.44*(u-.5)
				var row=.04+.89*u+.14*v
				var gap=.025+.010*sin(u*PI)+.004*cos(v*5)
				var pos=skirt_point(p,row,col)
				var normal=(skirt_point(p,row,col+.05)-skirt_point(p,row,col-.05)).cross(skirt_point(p,maxf(0,row-.05),col)-skirt_point(p,row+.05,col)).normalized()
				var overlap=lerpf(offsets[int(col)],offsets[int(col)+1],col-int(col))
				pos+=normal*(gap+overlap*(1.-smoothstep(.45,1.6,row)))
				pos.y+=.023
				st.add_vertex(pos)
		base+=(count+1)*7
	st.generate_normals()
	st.commit(mesh)
var bodice
func surface_points(boots):
	var sk=boots.get_node(boots.skeleton)
	var tr=[]
	for i in boots.skin.get_bind_count():
		var bone=sk.find_bone(boots.skin.get_bind_name(i))
		if bone<0:bone=boots.skin.get_bind_bone(i)
		tr.append(space*sk.get_bone_global_pose(bone)*boots.skin.get_bind_pose(i))
	var verts=PackedVector3Array()
	for surface in ( [0] if boots==bodice else range(boots.mesh.get_surface_count())):
		var ar=boots.mesh.surface_get_arrays(surface)
		var count=ar[10].size()/ar[0].size()
		for i in range(0,ar[0].size(),3 if boots==bodice else maxi(1,ar[0].size()/(180 if male or not wizard else 50))):
			if boots==bodice and (absf(ar[0][i].x)>.183 or ar[0][i].y>1.114):continue
			var point=Vector3.ZERO
			for j in count:
				var idx=i*count+j
				if ar[11][idx]>0:point+=(tr[ar[10][idx]]*ar[0][i])*ar[11][idx]
			verts.append(point)
	return verts
func fit(p:PackedVector3Array):
	var widths=[.146,.168,.190,.197,.201,.204,.208,.213,.218,.223,.228,.233,.238,.243,.248,.252,.256,.260]
	var front=[.118,.116,.114,.113,.114,.117,.122,.132,.145,.170,.177,.184,.191,.198,.205,.212,.219,.226]
	var back=[.113,.138,.164,.168,.169,.170,.172,.178,.184,.190,.196,.202,.208,.214,.220,.226,.232,.238]
	var rest_x=[.151,.168,.198,.211,.224,.228,.229,.231,.235,.240,.246,.255,.266,.276,.279,.278,.275,.271]
	var rest_front=[.128,.145,.164,.163,.169,.185,.192,.188,.187,.190,.201,.214,.215,.227,.232,.232,.227,.221]
	var rest_back=[.117,.141,.185,.203,.204,.196,.189,.192,.198,.203,.210,.219,.231,.243,.248,.247,.244,.240]

	var verts:PackedVector3Array=surface_points(boots)
	var sk=bodice.get_parent()
	for side in ["_L","_R"]:
		var ank=space*sk.get_bone_global_pose(sk.find_bone("Ankle"+side)).origin
		var knee=space*sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
		for i in 6:
			var pos=ank.lerp(knee,i*.19)
			verts.append(pos)
	var buckets:Array[PackedVector3Array]=[]
	var calves:Array[PackedVector3Array]=[]
	for i in 32:calves.append(PackedVector3Array())
	for i in 32:buckets.append(PackedVector3Array())
	for vi in verts.size():
		var v:Vector3=verts[vi]
		var target=calves if vi>=verts.size()-12 else buckets
		for i in range(maxi(0,floori((v.y-.14)*24.)),mini(32,floori((v.y+.066)*24.)+1)):
			target[i].append(v)
	for k in 576:
		var row=k/32
		var a=TAU*(k%32)/32.
		var n:=Vector3(sin(a),0,cos(a))
		var v:Vector3=p[k]
		# Neutral skirt relative to Rowan's measured waist and seat (metres).
		# Keep the animated stride displacement beyond the standing profile.
		if row<18:
			v.x*=widths[row]/rest_x[row]+.011*exp(-pow((row-4.)/1.8,2))
			var target=front[row] if v.z>=0 else back[row]
			var rest=rest_front[row] if v.z>=0 else rest_back[row]
			v.z-=signf(v.z)*(rest-target)*minf(1.,absf(v.z)/rest)
			# Preserve the fabric across the back as the seat curves away.
			if row>=2 and row<=6 and n.z<0:
				v.z-=.006*pow(sin(2*a),2)*smoothstep(.0,.6,-n.z)
		if row>=7:
			var extra:=0.
			var bin:=clampi(floori(v.y*24.),0,31)
			for b:Vector3 in buckets[bin]:
				if b.y<v.y-.066 or b.y>v.y+.14:continue
				var diff:=b-v
				if diff.dot(n)+.048<=extra:continue
				var edge:=absf(diff.x*n.z-diff.z*n.x)
				extra=maxf(extra,diff.dot(n)+.048-edge*.30-absf(diff.y)*.35)
			for b:Vector3 in calves[bin]:
				var diff:=b-v
				if diff.y<-.066 or diff.y>.14:continue
				extra=maxf(extra,diff.dot(n)+.110-absf(diff.x*n.z-diff.z*n.x)*.30-absf(diff.y)*.35)
			v+=n*minf(.33,extra)
			v.y+=smoothstep(13.,17.,row)*minf(.1,extra*.55+.009)
			if running and n.z<0. and (male or not wizard):
				# Follow the lifted heel with a broad rear panel instead of a point.
				for b:Vector3 in buckets[bin]:
					var allowance=.062-.25*absf(b.x-v.x)-.26*absf(b.y-v.y)
					v.z=minf(v.z,lerpf(v.z,b.z-allowance,smoothstep(.05,.55,-n.z)))
		p[k]=v
	for j in range(16,8,-1):
		for c in 32:
			var k=j*32+c
			var n=Vector3(sin(TAU*c/32.),0,cos(TAU*c/32.))
			p[k]+=n*maxf(0.,(p[k+32]-p[k]).dot(n)-.063)
	for iteration in 4:
		var prior=p.duplicate()
		for k in range(288,544):
			var avg=(prior[k-32].x+prior[k+32].x)*.5
			p[k].x=lerpf(prior[k].x,avg,.66)
	for pass_i in 2:
		var old=p.duplicate()
		for k in range(64,576):
			var l=k-1 if k%32 else k+31
			var r=k+1 if k%32<31 else k-31
			p[k]=old[k]*.6+(old[l]+old[r])*.2
var fabrics=[]
var springs={}
var tail_lag=Vector3.ZERO
var dt=0.
func build_shader():
	var data=sweeps[2]
	var image=Image.create(385,82,false,Image.FORMAT_RGBAF)
	for j in 82:
		for i in 384:
			var d=data[1][j][i]
			image.set_pixel(i+1,j,Color(d[0],d[1],d[2],1))
	motion=ImageTexture.create_from_image(image)
	shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color;
uniform sampler2D displacement : filter_nearest,repeat_disable;
uniform vec3 sample_frames;
uniform vec3 elbow_l;
uniform vec3 wrist_l;
uniform vec3 elbow_r;
uniform vec3 wrist_r;
uniform mat4 to_actor;
uniform float fullness;
uniform float ease;
uniform bool checked;
uniform sampler2D cut_pattern : filter_nearest,repeat_disable;
uniform sampler2D weave_map : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 cloth_pos;
varying vec3 cloth_n;
void vertex(){
	// Immutable coordinates from the unposed garment survive skinning and turns.
	if(checked){
		ivec2 cell=ivec2(VERTEX_ID%256,2*(VERTEX_ID/256));
		cloth_pos=texelFetch(cut_pattern,cell,0).xyz;
		cloth_n=texelFetch(cut_pattern,cell+ivec2(0,1),0).xyz;
	}
	int col=int(round(UV2.x*512.0));
	if(col>0 && col<=384){
	VERTEX=(to_actor*vec4(VERTEX,1.)).xyz;
	VERTEX+=mix(texelFetch(displacement,ivec2(col,int(sample_frames.x)),0).xyz,texelFetch(displacement,ivec2(col,int(sample_frames.y)),0).xyz,sample_frames.z);
	
		vec3 e=col<=192 ? elbow_l : elbow_r;
		vec3 w=col<=192 ? wrist_l : wrist_r;
		vec3 axis=normalize(w-e);
		float t=dot(VERTEX-e,axis)/length(w-e);
		vec3 center=mix(e,w,t);
		vec3 radial=VERTEX-center;
		vec3 dir=normalize(radial);
		vec3 down=vec3(0.,-1.,0.)+axis*axis.y;
		float lower=dot(dir,down)/max(.30,length(down));
		float radius=mix(.059,.039,smoothstep(.31,.94,t));
		float free_side=smoothstep(-.37,.83,lower);
		radius+=ease;
		float r=mix(radius,max(radius,length(radial)*fullness),free_side);
		if(((col-1)%192)/16>=8){r-=0.004;}
		VERTEX=mix(VERTEX,center+dir*r,smoothstep(-.12,.48,t));
		VERTEX=(inverse(to_actor)*vec4(VERTEX,1.)).xyz;
	}
}
void fragment(){
	ALBEDO=tint.rgb;
	if(checked){
		vec3 w=pow(abs(cloth_n),vec3(5.0));
		w/=max(.001,w.x+w.y+w.z);
		vec3 p=cloth_pos*6.88;
		ALBEDO=w.x*texture(weave_map,p.zy).rgb+w.z*texture(weave_map,p.xy).rgb+w.y*texture(weave_map,p.xz).rgb;
	}
	ROUGHNESS=0.94;
}"""
	
func cut_pattern(surface):
	var ar=bodice.mesh.surface_get_arrays(surface)
	var verts:PackedVector3Array=ar[0]
	var normals:PackedVector3Array=ar[1]
	var tex=Image.create(256,2*ceili(verts.size()/256.),false,Image.FORMAT_RGBAF)
	var rest=Transform3D.IDENTITY
	for i in verts.size():
		var p=rest*verts[i]
		var n=(rest.basis*normals[i]).normalized()
		tex.set_pixel(i%256,2*(i/256),Color(p.x,p.y,p.z))
		tex.set_pixel(i%256,2*(i/256)+1,Color(n.x,n.y,n.z))
	return ImageTexture.create_from_image(tex)
func prepare_sleeves():
	if not shader:build_shader()
	fabrics.clear()
	plaid_top=null
	for i in bodice.mesh.get_surface_count():
		if i not in [1,3]:continue
		var mat=ShaderMaterial.new()
		mat.shader=shader
		if not wizard and i==3:mat.set_shader_parameter("cut_pattern",cut_pattern(3))
		mat.set_shader_parameter("displacement",motion)
		mat.set_shader_parameter("ease",.004 if male else .0)
		mat.set_shader_parameter("fullness",1.37 if wizard else 1.)
		mat.set_shader_parameter("tint",bodice.mesh.surface_get_material(i).albedo_color)
		bodice.set_surface_override_material(i,mat)
		fabrics.append(mat)

func follow(id,target,frequency,damping,limit):
	if not springs.has(id):
		springs[id]=[target,Vector3.ZERO]
	var state=springs[id]
	var count=maxi(1,ceili(dt*120))
	var h=dt/count
	for step in count:
		var pull=(target-state[0])*frequency*frequency-state[1]*damping
		state[1]+=pull*h
		state[0]+=state[1]*h
	var lag=(state[0]-target).limit_length(limit)
	state[0]=target+lag
	return lag
func pose_sleeves():
	var count=40 if combat else (17 if running else 25)
	var offset=42 if combat else (25 if running else 0)
	var f=phase*count
	var sk=bodice.get_node(bodice.skeleton)
	for side in ["L","R"]:
		var bone=sk.find_bone("Elbow_"+side)
		var xf=space*sk.get_bone_global_pose(bone)*sk.get_bone_global_rest(bone).affine_inverse()*space.affine_inverse()
		var s=1. if side=="L" else -1.
		for mat in fabrics:
			mat.set_shader_parameter("elbow_"+side.to_lower(),xf*Vector3(s*.54,1.431,-.039))
			mat.set_shader_parameter("wrist_"+side.to_lower(),xf*Vector3(s*.78,1.431,-.039))
	for mat in fabrics:
		mat.set_shader_parameter("tint",(border if mat==fabrics[int(wizard)] else linen).albedo_color)
		mat.set_shader_parameter("checked",tartan and mat==fabrics[1])
		if tartan:mat.set_shader_parameter("weave_map",plaid.albedo_texture)
		mat.set_shader_parameter("to_actor",space)
		mat.set_shader_parameter("sample_frames",Vector3(offset+int(f),offset+(int(f)+1)%count,f-int(f)))

func animate_fabric(points):
	pose_sleeves()
	tail_lag=follow("ties",points[194],16.,18.,.072)
	# The waist remains fixed. Each column follows the CC5 path with limited lag.
	var lag=[]
	for c in 32:
		lag.append(follow(c,points[512+c],19.,23.,.085))
	for j in range(7,18):
		for c in 32:
			var n=Vector3(sin(TAU*c/32.),0,cos(TAU*c/32.))
			var shift=(lag[c]*2+lag[(c+31)%32]+lag[(c+1)%32])*.25
			shift-=n*minf(0.,shift.dot(n))
			points[j*32+c]+=shift*.42*smoothstep(6.,17.,j)
