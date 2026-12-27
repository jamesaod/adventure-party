extends Node3D
## Household and street sounds follow resident IDs, independent of the actor pool.
var town
var cast
var beds={}
var occupied={}
var covers={}
var fabrics=[]
var speech=preload("res://storm_speech.gd").new()
var ambience=preload("res://storm_ambience.gd").new()
var players=[]
var sounds={}
var variants={}
var steps={}
var outside_voices=0
const MAX_STEPS=4
const HEARING=7.5
var last={}
var audible={}
var played={}
var boots
var pillow=BoxMesh.new()
var enabled=true
var muted=false
var listener_room=-1
func setup(city,library,people):
	town=city
	cast=library
	var file=FileAccess.open("res://storm_night.bin",FileAccess.READ)
	file.seek_end(-4)
	var size=file.get_32()
	file.seek_end(-4-size)
	var data=JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
	cast.load_parts(file,data.parts)
	add_child(speech)
	speech.setup(file,data,cast)
	add_child(ambience)
	ambience.setup(cast)
	for key in data.sounds:
		var sound=AudioStreamWAV.new()
		sound.mix_rate=int(data.rate)
		sound.format=AudioStreamWAV.FORMAT_16_BITS
		sound.data=cast.unpack(file,data.sounds[key])
		var group=key.rstrip("0123456789")
		if not sounds.has(group):sounds[group]=[]
		sounds[group].append(sound)
	for i in 12:
		var player=AudioStreamPlayer3D.new()
		player.unit_size=2.35
		player.max_distance=10.
		player.max_db=-6.
		add_child(player)
		players.append(player)
	for tint in town.CLOTH:
		var mat=StandardMaterial3D.new()
		mat.roughness=1.
		mat.vertex_color_use_as_albedo=true
		mat.albedo_color=tint.lightened(.09)
		fabrics.append(mat)
	boots=make_boots()
	pillow.size=Vector3(.597,.162,.374)
	pillow.material=StandardMaterial3D.new()
	pillow.material.albedo_color=Color("d9c7a4")
	for p in people:
		for entry in p.routines.values():
			if entry[0]!="sleep":continue
			var floor_id=roundi((entry[3].y-.104)/town.STOREY)
			for prop in town.plans[int(p.get("lodging",p.home))].items[floor_id]:
				if prop[0]!="bed":continue
				var frame=Transform3D(Basis(Vector3.UP,entry[4]),Vector3(prop[1],entry[3].y,prop[2]))
				var local=frame.affine_inverse()*entry[3]
				if absf(local.z)>.01 or absf(absf(local.x)-.365)>.01:continue
				p.bed_frame=frame
				p.side=0 if local.x<0 else 1
				break
			assert(p.has("bed_frame"))
func make_boots():
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		var rings=[]
		for row in [[.006,.08,.142,.034],[.038,.082,.144,.035],[.086,.077,.131,.03],[.114,.064,.08,-.023],[.278,.087,.091,-.028],[.31,.09,.095,-.03],[.311,.067,.069,-.03],[.185,.06,.065,-.03]]:
			var ring=[]
			for j in 10:
				var a=TAU*j/10.
				ring.append(Vector3(.103*side+row[1]*cos(a),row[0],row[3]+row[2]*sin(a)))
			if rings:
				for j in 10:
					surface.set_color(Color(["352722","704431","774b37","58342a","8c6446","654834","2b1d17"][rings.size()-1]))
					for pt in [rings[-1][j-1],rings[-1][j],ring[j],rings[-1][j-1],ring[j],ring[j-1]]:surface.add_vertex(pt)
			rings.append(ring)
	surface.generate_normals()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.albedo_color=Color("604730")
	surface.set_material(mat)
	return surface.commit()
func cover(left,right):
	var key=left*16+right
	if covers.has(key):return covers[key]
	# One sheet with two contours. The empty half rests flat on the bed.
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous=[]
	var rows=[-.316,-.296,-.25,-.232,-.21,-.165,-.10,.015,.14,.26,.39,.51,.63,.72,.80,.89,.977,1.013,1.022]
	for row in rows.size():
		var strip=[]
		for j in 33:
			var x=(j-16)*.047
			var z=rows[row]
			var f=0.
			for side in [-1.,1.]:
				var fill=(left if side<0 else right)/10.
				var dx=absf(x-side*.365)
				var width=.102+.093*(1.-smoothstep(-.13,.5,z))
				var fall=1.-smoothstep(width,.40,dx)
				var rise=.352-.135*smoothstep(-.26,.145,z)-.068*smoothstep(.145,.54,z)+.053*smoothstep(.63,.8,z)-.14*smoothstep(.817,1.03,z)
				f=maxf(f,fill*fall*rise)
			var y=.737+f
			if row==0 or row==rows.size()-1:y=.727
			else:
				y+=.010*sin(21.*z+5.*x)+.007*cos(24.*x+13.*z)
				y=maxf(.728,y)
				if row<4:y+=.022
			strip.append(Vector3(x,y,z+.014*sin(8.*x)*(1.-smoothstep(-.25,.84,z))))
			if row>0 and j>0:
				var value=1. if row in [2,4,14] or j in [2,31] else .59+.035*cos(j*1.2+row*.6)
				surface.set_color(Color(value,value,value))
				for pt in [previous[j-1],previous[j],strip[j],previous[j-1],strip[j],strip[j-1]]:surface.add_vertex(pt)
		previous=strip
	surface.index()
	surface.generate_normals()
	covers[key]=surface.commit()
	return covers[key]
func reset_sound():
	speech.reset()
	ambience.reset()
	for player in players:player.stop()
	last.clear()
	steps.clear()
func begin_frame(paused):
	paused=paused or not enabled
	occupied.clear()
	audible.clear()
	if muted!=paused or listener_room!=town.room_id:
		listener_room=town.room_id
		reset_sound()
		muted=paused
	outside_voices=0
	if not muted and listener_room<0:
		for player in players:
			if player.playing:outside_voices+=1
func update_person(p,body,clock,surface):
	var changed=p.change>=1.46
	var layer="Tucked_" if p.change>=4.47 else ("Linen_" if changed else "")
	var model=cast.meshes[layer+p.look[0]]
	if body.get_child(0).mesh!=model:body.get_child(0).mesh=model
	if changed:
		var key=p.bed_frame.origin
		if not beds.has(key):
			var base=Node3D.new()
			add_child(base)
			base.transform=p.bed_frame
			var blanket=MeshInstance3D.new()
			blanket.material_override=fabrics[int(p.home)%4]
			base.add_child(blanket)
			for side in [-1.,1.]:
				var pair=MeshInstance3D.new()
				pair.mesh=boots
				pair.position=Vector3(side*.232,.006,1.32)
				pair.rotation.y=.116*side
				base.add_child(pair)
				pair.add_child(MeshInstance3D.new())
			for side in [-1.,1.]:
				var cushion=MeshInstance3D.new()
				cushion.mesh=pillow
				cushion.position=Vector3(side*.365,.789,-.703)
				cushion.rotation.x=.135
				base.add_child(cushion)
			beds[key]=base
		# The watch keeps its own helmet with its boots. Reuse the original
		# mesh in rest space, with the rim sitting just above the rug.
		var pair=beds[key].get_child(p.side+1)
		var helmet=pair.get_child(0)
		helmet.visible=p.look[1].begins_with("Helmet_")
		if helmet.visible and helmet.mesh!=cast.meshes[p.look[1]]:
			helmet.mesh=cast.meshes[p.look[1]]
			helmet.material_override=cast.dyes[p.dye]
			var side=-1. if p.side==0 else 1.
			helmet.rotation.y=side*.22
			helmet.position=Vector3(.399*side,.004-helmet.mesh.get_aabb().position.y,.023)
		if not occupied.has(key):occupied[key]=Vector2i(-1,-1)
		var filled=occupied[key]
		filled[p.side]=roundi(10.*smoothstep(4.21,4.52,p.change))
		occupied[key]=filled
	if not muted:
		if listener_room<0:street(p,body.position,clock,surface)
		else:listen(p,body.position,clock)
func finish_frame():
	if not muted and listener_room<0:
		speech.update(get_parent())
		ambience.update(get_parent(),get_process_delta_time())
	for key in beds.keys():
		if not occupied.has(key):
			beds[key].queue_free()
			beds.erase(key)
			continue
		var base=beds[key]
		var fill=occupied[key]
		for j in 2:
			base.get_child(j+1).visible=fill[j]>=0
			base.get_child(j+3).visible=fill[j]>0
		var cloth=base.get_child(0)
		cloth.visible=fill.x>0 or fill.y>0
		if cloth.visible:cloth.mesh=cover(maxi(0,fill.x),maxi(0,fill.y))
	for id in last.keys():
		if not audible.has(id):last.erase(id)
	for id in steps.keys():
		if not audible.has(id):steps.erase(id)
func sound(kind,p,position,db,bank=""):
	if bank=="":bank=kind
	var clips=sounds[bank]
	for player in players:
		if player.playing:continue
		# Alternate takes per resident, regardless of other voices in the mix.
		var key=str(p.id)+bank
		var index=variants.get(key,(p.id*17+3)%clips.size())
		# Step sizes coprime to the 8, 10 and 12 take banks use every recording.
		var jump=7 if clips.size()>=8 and p.phase>PI else 1
		variants[key]=(index+jump)%clips.size()
		player.stream=clips[index]
		player.unit_size=2.35
		player.max_distance=HEARING if listener_room<0 else (3.8 if kind=="breath" else 10.)
		player.position=position
		player.volume_db=db
		player.pitch_scale=1.+.037*sin(p.phase+index*1.54)
		player.play()
		played[kind]=played.get(kind,0)+1
		if listener_room<0:outside_voices+=1
		return
# The leg solver plants alternating feet at whole multiples of PI. Only
# a continuous stride crossing a contact can make a sound, never a spawn.
static func surface_bank(p,surface):
	if is_equal_approx(surface,.11):return "step"
	if not (is_equal_approx(surface,.104) or is_equal_approx(surface,.036)):return ""
	if p.motion.alert or p.motion.broad:return "stone_heavy"
	if p.apprentice or p.motion.youth>.35 or p.motion.senior>.48:return "stone_light"
	return "stone_medium"

func street(p,position,clock,surface):
	if p.in_house or p.door>=0 or not p.travel or p.street_step<.55 or p.motion.blend<.35:return
	if position.distance_squared_to(town.player.position)>HEARING*HEARING:return
	var bank=surface_bank(p,surface)
	if bank=="":return
	var tick=floori(p.gait/PI)
	var prev=steps.get(p.id)
	audible[p.id]=true
	steps[p.id]=[p.idx,tick,clock,position]
	if prev==null or prev[0]!=p.idx or tick-prev[1]!=1:return
	if clock<=prev[2] or clock-prev[2]>.26 or outside_voices>=MAX_STEPS:return
	var delta=position-prev[3]
	if delta.length_squared()<.0000001 or delta.length_squared()>.36:return
	var side=1. if tick%2==0 else -1.
	var foot=position+Vector3(p.dir.y*side,.9,-p.dir.x*side)*.10
	# Reject sounds through intervening masonry. Check only on contact.
	var ray=PhysicsRayQueryParameters3D.create(town.cam.global_position,foot+Vector3.UP*.58)
	ray.exclude=[town.player.get_rid()]
	if not town.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return
	var gain=-13. if bank=="stone_heavy" else (-17. if bank=="stone_light" else -15.)
	sound(bank,p,foot,gain)
func listen(p,position,clock):
	if not p.in_house or town.room_id<0 or p.room!=town.room_id:return
	if absf(position.y+.81-town.player.position.y)>2.25 or position.distance_squared_to(town.player.position)>84.:return
	audible[p.id]=true
	var tick=floori(p.gait/PI)
	var cycle=floori((clock+p.phase)/4.55)
	var meal=floori((clock+p.phase)/11.7)
	var previous=last.get(p.id)
	last[p.id]=[p.change,tick,cycle,meal,p.stroll,p.task]
	if previous==null:return
	if p.stroll and previous[4] and previous[1]!=tick:
		sound("step",p,position+Vector3.UP*.14,-15.)
	if p.task=="sleep" and previous[5]=="sleep":
		var ear=position+Vector3.UP*.95
		var early=minf(p.change,previous[0])
		var late=maxf(p.change,previous[0])
		if early<.5 and late>=.5 and p.job.begins_with("Watch"):sound("mail",p,ear,-16.)
		for at in [1.12,1.52]:
			if early<at and late>=at:sound("boots",p,position,-14.)
		if early<3.34 and late>=3.34:sound("creak",p,ear,-17.)
		if early<4.25 and late>=4.25:sound("linen",p,ear,-15.)
		if early>5. and previous[2]!=cycle and ear.distance_squared_to(town.player.position)<3.8*3.8:
			sound("breath",p,ear,-24.,"breath_f" if "_Female_" in p.look[0] else "breath_m")
	elif p.task=="eat" and p.rest>.95 and previous[3]!=meal:
		sound("cup",p,position+Vector3.UP*.92,-19.)
func verify(sim):
	var old=sim.rate
	var saved=sim.time
	var total=0
	for bank in sounds.values():
		for clip in bank:
			assert(clip.mix_rate==24000 and clip.data.size()>0)
			total+=1
	assert(total==50 and sounds.step.size()==12)
	for p in sim.people:
		assert(surface_bank(p,.11)=="step" and surface_bank(p,-.038)=="")
		assert(surface_bank(p,.104)==surface_bank(p,.036))
		assert(sounds.has(surface_bank(p,.036)))
	# Cross a real seated resident's cup contact, then return outside.
	var person=sim.people[29]
	town.start_view(3)
	town.room_id=7
	town.player.position=Vector3(-29.34,.91,-8.24)
	var contact=ceil((1116.*6.+person.phase)/11.7)*11.7-person.phase
	sim.rate=0
	sim.seek((contact-.3)/6.)
	played.clear()
	while sim.time*6.<contact+.4:await sim.get_tree().process_frame
	print("Meal audio ",played)
	assert(played.has("cup") and steps.is_empty())
	town.start_view(0)
	sim.seek(600.)
	played.clear()
	var peak=-200.
	var voices=0
	while sim.time<600.75:
		await sim.get_tree().process_frame
		voices=maxi(voices,outside_voices)
		peak=maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))
	print("Street audio ",played," max voices ",voices," peak ",peak," dB")
	assert(voices>0 and voices<=MAX_STEPS and peak<0. and peak>-75.)
	assert(played.get("stone_light",0)+played.get("stone_medium",0)+played.get("stone_heavy",0)>0)
	for kind in played:assert(kind.begins_with("stone_") or kind=="step")
	# Compare the exact same market interval with and without the audio pass.
	for on in [false,true]:
		enabled=on
		sim.seek(600.)
		for i in 6:await sim.get_tree().process_frame
		var stamp=Time.get_ticks_usec()
		var frames=0
		while sim.time<600.4:
			await sim.get_tree().process_frame
			frames+=1
		print("Market audio enabled ",on," FPS ",snappedf(frames*1000000./(Time.get_ticks_usec()-stamp),.1))
	# Listen close to a moving resident of each weight in the actual town.
	for bank in ["stone_heavy","stone_medium","stone_light"]:
		sim.seek(600.)
		var found=false
		for p in sim.people:
			if not p.travel or p.in_house or p.door>=0 or p.greeting!=null:continue
			if surface_bank(p,sim.level(p.target))!=bank:continue
			var dist=(sim.time-p.begin)*6.*p.motion.speed
			var lengths=sim.distances[p.track]
			var j=lengths.bsearch(dist)
			if j>=lengths.size() or lengths[j]-dist<5.:continue
			var eye=sim.Motion.viewpoint(sim,p,false)
			if eye==null:continue
			sim.Motion.show(sim,p,eye,false)
			found=true
			break
		assert(found)
		played.clear()
		peak=-200.
		while sim.time<600.5:
			await sim.get_tree().process_frame
			peak=maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))
		print("Street audio close ",bank," ",played," peak ",peak," dB")
		assert(played.has(bank) and peak<0. and peak>-60.)
		sim.inspector.close()
	played.clear()
	for speed in [1,2,3,0]:
		sim.rate=speed
		if speed==0:town.start_view(4)
		for j in 4:await sim.get_tree().process_frame
		assert(steps.is_empty() and played.is_empty() and muted)
	print("Sound checks passed for ",total," pack clips, room filtering, pause, fast time and overhead")
	town.start_view(0)
	sim.rate=old
	sim.seek(saved)
