extends RefCounted
## Original Viking Realm meshes share a rest rig and palette materials.
var meshes={}
var dyes=[]
var rig
var skin
var indices={}
var joints=[]
func unpack(f,pair):
	f.seek(int(pair[0]))
	return f.get_buffer(int(pair[1]))
func triples(bytes):
	var ar=bytes.to_float32_array()
	var result=PackedVector3Array()
	result.resize(ar.size()/3)
	for i in result.size():result[i]=Vector3(ar[i*3],ar[i*3+1],ar[i*3+2])
	return result
func _init():
	var file=FileAccess.open("res://storm_people.bin",FileAccess.READ)
	file.seek_end(-4)
	var count=file.get_32()
	file.seek_end(-4-count)
	rig=JSON.parse_string(file.get_buffer(count).get_string_from_utf8())
	for i in rig.names.size():
		indices[rig.names[i]]=i
		var v=rig.joints[i]
		joints.append(Vector3(v[0],v[1],v[2]))
	load_parts(file,rig.parts)
	for pair in rig.palettes:
		var img=Image.create_from_data(512,512,false,Image.FORMAT_RGB8,unpack(file,pair))
		img.generate_mipmaps()
		var cloth=StandardMaterial3D.new()
		cloth.albedo_texture=ImageTexture.create_from_image(img)
		cloth.roughness=.94
		dyes.append(cloth)
func load_parts(file,parts):
	for key in parts:
		var fields=parts[key]
		var ar=[]
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=triples(unpack(file,fields[0]))
		if key.begins_with("Helmet_"):
			var verts=ar[Mesh.ARRAY_VERTEX]
			for j in verts.size():verts[j].y+=.047
			ar[Mesh.ARRAY_VERTEX]=verts
		ar[Mesh.ARRAY_NORMAL]=triples(unpack(file,fields[1]))
		var uv=unpack(file,fields[2]).to_float32_array()
		var tex=PackedVector2Array()
		tex.resize(uv.size()/2)
		for i in tex.size():tex[i]=Vector2(uv[2*i],uv[2*i+1])
		ar[Mesh.ARRAY_TEX_UV]=tex
		if not key.begins_with("SM_Prop_"):
			ar[Mesh.ARRAY_BONES]=unpack(file,fields[3]).to_int32_array()
			ar[Mesh.ARRAY_WEIGHTS]=unpack(file,fields[4]).to_float32_array()
		ar[Mesh.ARRAY_INDEX]=unpack(file,fields[5]).to_int32_array()
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		meshes[key]=mesh
func actor(parent):
	var body=Skeleton3D.new()
	parent.add_child(body)
	for i in rig.names.size():
		body.add_bone(rig.names[i])
		var p=int(rig.parents[i])
		body.set_bone_parent(i,p)
		body.set_bone_rest(i,Transform3D(Basis.IDENTITY,joints[i]-(joints[p] if p>=0 else Vector3.ZERO)))
	body.reset_bone_poses()
	if skin==null:skin=body.create_skin_from_rest_transforms()
	for i in 3:
		var part=MeshInstance3D.new()
		part.skeleton=NodePath("..")
		part.skin=skin
		body.add_child(part)
	body.add_child(Node3D.new())
	return body
func dress(body,person):
	body.visible=true
	body.scale=Vector3.ONE*person.height
	for i in 3:
		var part=body.get_child(i)
		part.mesh=meshes.get(person.look[i])
		part.visible=part.mesh!=null
		part.material_override=dyes[person.dye]
func prop(parent,kind,where,scale_factor=1.,angle=0.):
	var item=MeshInstance3D.new()
	item.mesh=meshes["SM_Prop_"+kind+"_01"]
	item.material_override=dyes[0]
	item.scale=Vector3.ONE*scale_factor
	item.rotation.y=angle
	item.position=where
	parent.add_child(item)
	return item
func pole(parent,a,b,width,color,glow=false):
	var shape=CylinderMesh.new()
	shape.radial_segments=6
	shape.top_radius=width*.77
	shape.bottom_radius=width
	shape.height=a.distance_to(b)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.emission_enabled=glow
	mat.emission=Color(color)
	mat.emission_energy_multiplier=3.
	var piece=MeshInstance3D.new()
	piece.mesh=shape
	piece.material_override=mat
	piece.position=(a+b)*.5
	piece.quaternion=Quaternion(Vector3.UP,a.direction_to(b))
	parent.add_child(piece)
	return piece
func gear(body,kind):
	var carry=body.get_child(3)
	if carry.get_meta("kind","")==kind:return
	carry.set_meta("kind",kind)
	for child in carry.get_children():child.queue_free()
	match kind:
		"Hammer","Mallet":
			pole(carry,Vector3(0,.04,-.15),Vector3(0,-.09,.35),.026,"6d422a")
			var edge=pole(carry,Vector3(0,-.19,.31),Vector3(0,.03,.31),.073,"474950" if kind=="Hammer" else "945d35")
			edge.rotation.x=-.17
		"Tankard":
			pole(carry,Vector3(0,-.08,0),Vector3(0,.09,0),.083,"a67340")
			pole(carry,Vector3(0,.08,0),Vector3(0,.10,0),.085,"deba80")
		"Bread":
			prop(carry,"Flatbread",Vector3(0,-.02,0),.325)
		"Basket":prop(carry,kind,Vector3(-.07,-.45,0),.75)
		"Sack":prop(carry,kind,Vector3(-.08,-.43,0),.67)
		"Rod":
			var tip=Vector3(0,1.,2.4)
			pole(carry,-tip*.11,tip,.025,"6b452a")
			var line=pole(carry,Vector3.ZERO,Vector3.UP,.005,"564733")
			var bobber=pole(carry,Vector3.ZERO,Vector3.UP*.14,.043,"d04824")
			carry.set_meta("fishing_line",line)
			carry.set_meta("bobber",bobber)
		"Lamp":
			pole(carry,Vector3.ZERO,Vector3.DOWN*.22,.022,"47342a")
			pole(carry,Vector3.DOWN*.2,Vector3.DOWN*.42,.094,"ffae45",true)
			for y in [-.2,-.42]:pole(carry,Vector3.UP*y,Vector3.UP*(y-.035),.126,"47342a")
			var lamp=OmniLight3D.new()
			lamp.position=Vector3(0,-.3,.14)
			lamp.light_color=Color("ffb452")
			lamp.light_energy=2.6
			lamp.omni_range=5.
			carry.add_child(lamp)
func pose(body,phase,step,clock,activity,task="",rest=0.,bend=0.,social=null,motion=null):
	var sleeping=rest if task=="sleep" else 0.
	var seated=rest-sleeping
	var eating=seated if task=="eat" else 0.
	var focus=social.focus if social else 0.
	var talk=social.speak if social else 0.
	var listen=social.listen if social else 0.
	var nod=social.nod if social else 0.
	var bite=smoothstep(.1,.93,sin(clock*1.61))*eating*(1.-talk)
	var moving=motion.blend
	var outdoor=moving if not motion.inside else 0.
	var idle=(1.-step)*(1.-rest)*(1.-bend)
	var shift=idle*(sin(clock*(.8+motion.habit*.13))*.7+.3*sin(clock*1.63))*motion.expression
	var twist=(talk*(.085+.11*social.beat)-.12*listen)*social.side if social else 0.
	if social:shift+=idle*social.side*(.83*listen-.48*talk)
	var scale_y=body.scale.y
	body.set_bone_pose_rotation(indices.Hips,Quaternion(Vector3.RIGHT,-PI*.5*sleeping))
	var carry=body.get_child(3)
	var item=carry.get_meta("kind","")
	var wave=sin(phase)*step
	var support=cos(phase)
	var gait_wave=lerpf(wave,-support,moving)
	var breathing=sin(clock*2.3)
	var busy=activity in ["Selling","Buying","Unloading","Visiting","Trading","Fishing"]
	var reach=(.5+.5*sin(clock*2.1))*(1.-step) if busy else 0.
	var lean=.035*step+.015*breathing+.13*reach+.15*seated+.64*bend+.255*sleeping+.105*talk+.064*listen-.035*focus
	lean+=outdoor*(motion.lean-.035)
	var lift=seated*(.592/scale_y-joints[indices.Hips].y)+sleeping*(.86/scale_y-joints[indices.Hips].y)
	var bob=.006*breathing+.021*step*cos(2.*phase)
	var lateral=.023*wave
	var stride=motion.stride_now/scale_y
	if moving>0.:
		# Lower the pelvis at double support so both soles can reach the ground.
		var dip=.022+.038*stride*stride*support*support
		bob=lerpf(bob,-dip,moving)
		lateral=lerpf(lateral,motion.sway*sin(phase),moving)
	body.set_bone_pose_position(indices.Hips,joints[indices.Hips]+Vector3(lateral+.038*shift,bob+lift,.03*sleeping))
	body.set_bone_pose_rotation(indices.Spine_01,Quaternion(Vector3.UP,-.108*gait_wave+twist+.064*motion.turn*outdoor)*Quaternion(Vector3.RIGHT,lean)*Quaternion(Vector3.BACK,.036*shift+.032*wave))
	var gaze=.32*sin(clock*.84)*(1.-.76*step-.94*rest)
	gaze=lerpf(gaze,gaze*motion.curiosity,idle)
	if outdoor>0.:gaze=lerpf(gaze,motion.scan(clock),outdoor)
	var pitch=.06*breathing-.4*lean+.24*seated+.115*sleeping+.10*bite
	pitch+=.058*motion.senior*(idle+outdoor)-.036*motion.youth*outdoor
	if social:
		gaze=lerpf(gaze,social.look,focus)-twist*.77
		pitch+=.21*nod-.185*focus*seated-.05*listen
	body.set_bone_pose_rotation(indices.Head,Quaternion(Vector3.UP,gaze)*Quaternion(Vector3.RIGHT,pitch)*Quaternion(Vector3.BACK,.138*listen+.034*talk))
	for s in [-1,1]:
		var end="_L" if s>0 else "_R"
		var leg=s*wave
		var knee=.065+(.50*maxf(0.,cos(phase)*s)+.12)*step
		var angles=Vector3(-.42*leg-.45*knee-1.49*seated,knee,.30*leg-.32*knee)
		if moving>0.:
			var cycle=fposmod(phase/TAU+(.5 if s<0 else 0.),1.)
			angles=angles.lerp(walk_leg(cycle,stride,bob,motion.lift),moving)
		body.set_bone_pose_rotation(indices["UpperLeg"+end],Quaternion(Vector3.RIGHT,angles.x))
		body.set_bone_pose_rotation(indices["LowerLeg"+end],Quaternion(Vector3.RIGHT,angles.y))
		body.set_bone_pose_rotation(indices["Ankle"+end],Quaternion(Vector3.RIGHT,angles.z))
		leg=s*gait_wave
		var swing=lerpf(.31,motion.swing*(1.+s*motion.arm_bias),moving)
		var curl=lerpf(.22,motion.elbow+.14*maxf(0.,leg),moving)
		var hand=reach if s<0 else reach*.32
		var scoop=bite if s<0 else 0.
		var write=.14*sin(clock*5.)*seated if task=="desk" and s<0 else 0.
		if s<0 and item!="" and item!="Bread":
			leg*=.15
			curl=lerpf(curl,.26,moving)
			hand=.88 if item in ["Rod","Lamp"] else .09
		body.set_bone_pose_rotation(indices["Shoulder"+end],Quaternion(Vector3.RIGHT,-swing*leg-.41*hand+.045+.035*breathing-.43*seated-.24*scoop+.192*sleeping+.33*bend+write)*Quaternion(Vector3.BACK,-s*(1.395-(.072 if motion.broad else .0)*(outdoor+idle)-.058*hand+.115*seated+.058*sleeping)))
		body.set_bone_pose_rotation(indices["Elbow"+end],Quaternion(Vector3.UP,-s*(curl+.12*step+.85*hand+1.01*seated+.96*scoop+.04*sleeping+.35*bend)))
		var gesture=preload("res://storm_social.gd").hand(social,s,seated>.0) if social else Vector4.ZERO
		var point=Vector3(gesture.x,gesture.y,gesture.z)
		if seated>.0:
			var target=Vector3(.205*s,.972,.352)
			if task=="desk":
				target.z+=write*.52
				target.x*=.65
			elif s<0:
				target=Vector3(-.08,.976,.385).lerp(Vector3(-.046,1.225+(scale_y-1.)*.66,.25),bite)
			if gesture.w>0.:target=target.lerp(point,gesture.w)
			reach_hand(body,end,s,target/scale_y,seated)
		elif gesture.w>0.:
			reach_hand(body,end,s,point,gesture.w)
	if item!="":carry.position=body.get_bone_global_pose(indices.Hand_R)*Vector3(-.09,0.,.016)
	if item=="Rod":
		var line=carry.get_meta("fishing_line")
		var bobber=carry.get_meta("bobber")
		var water_y=(-1.08+.035*sin(clock*1.4)-body.global_position.y)/scale_y-carry.position.y
		line.position=Vector3(0,(1.+water_y)*.5,2.4)
		line.scale.y=1.-water_y
		bobber.position=Vector3(0,water_y+.032,2.4)
# Two-link IK to put the palm at the plate or mouth across different body scales.
func reach_hand(body,end,side,target,amount):
	var arm=indices["Shoulder"+end]
	var elbow=indices["Elbow"+end]
	var wrist=indices["Hand"+end]
	var upper=joints[elbow]-joints[arm]
	var lower=joints[wrist]-joints[elbow]+Vector3(.09*side,0,.016)
	var parent=body.get_bone_global_pose(body.get_bone_parent(arm)).basis
	var delta=target-body.get_bone_global_pose(arm).origin
	var forward=delta.normalized()
	var dist=clampf(delta.length(),.115,upper.length()+lower.length()-.001)
	var projection=(upper.length_squared()-lower.length_squared()+dist*dist)/(2.*dist)
	var bend=Vector3(side*.56,-1.,-.77).slide(forward).normalized()
	var first=forward*projection+bend*sqrt(maxf(0.,upper.length_squared()-projection*projection))
	var q=Quaternion(upper.normalized(),parent.inverse()*first.normalized())
	var r=Quaternion(lower.normalized(),q.inverse()*(parent.inverse()*(delta-first).normalized()))
	body.set_bone_pose_rotation(arm,body.get_bone_pose_rotation(arm).slerp(q,amount))
	body.set_bone_pose_rotation(elbow,body.get_bone_pose_rotation(elbow).slerp(r,amount))

# Solve the leg in the rig's sagittal plane. Local +Z is forward. The stance
# ankle moves back by exactly the root travel before the toe swings forward.
func walk_leg(cycle,stride,bob,clearance):
	var reach=(.25-cycle)*stride
	var rise=0.
	var roll=0.
	if cycle>.5:
		var t=(cycle-.5)*2.
		var arc=sin(PI*t)
		reach=-stride*(.25*cos(PI*t)+.25/PI*sin(TAU*t))
		rise=clearance*arc*arc*(1.+.27*cos(PI*t))
		roll=arc*(.16+.42*cos(PI*t))
		rise+=.12*maxf(0.,roll)+.06*maxf(0.,-roll)
	var hip=joints[indices.UpperLeg_L]
	var knee=joints[indices.LowerLeg_L]
	var ankle=joints[indices.Ankle_L]
	var upper=hip.y-knee.y
	var lower=Vector2(knee.y-ankle.y,knee.z-ankle.z).length()
	var vertical=hip.y-ankle.y+bob-rise
	var forward=ankle.z-hip.z+reach
	var bend=acos(clampf((vertical*vertical+forward*forward-upper*upper-lower*lower)/(2.*upper*lower),-1.,1.))
	var thigh=atan2(-forward,vertical)-atan2(lower*sin(bend),upper+lower*cos(bend))
	var shin=bend-atan2(knee.z-ankle.z,knee.y-ankle.y)
	return Vector3(thigh,shin,roll-thigh-shin)
