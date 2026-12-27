extends Node
## Local outdoor mix. Keep its random stream independent of resident schedules.
var clips={}
var layers={}
var targets={}
var emitters={}
var due={}
var rng=RandomNumberGenerator.new()
var elapsed=0.
var scan=0.
var last_seller=-1
var phrase=-1
var testing="--ambience-check" in OS.get_cmdline_user_args()
var heard={}

const TRADE_DB=-4.

func setup(cast):
	rng.seed=27138
	var f=FileAccess.open("res://storm_ambience.bin",FileAccess.READ)
	f.seek_end(-4)
	var n=f.get_32()
	f.seek_end(-4-n)
	var data=JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	for key in data.clips:
		var part=data.clips[key]
		var clip=AudioStreamWAV.new()
		clip.format=AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate=int(data.rate)
		clip.data=cast.unpack(f,part)
		clips[key]=clip
		if part[2]:
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_end=int(part[1])/2
			if key.begins_with("cart"):continue
			var layer=AudioStreamPlayer.new()
			layer.stream=clip
			add_child(layer)
			layers[key]=layer
	for key in ["trade","coins","wings","forge"]:
		var player=AudioStreamPlayer3D.new()
		player.unit_size=8. if key=="trade" else 5.
		player.max_distance={"trade":22.}.get(key,18.)
		player.max_db=-6.
		add_child(player)
		emitters[key]=player
	reset()
	if testing:verify.call_deferred()

func reset():
	for layer in layers.values():layer.stop()
	for player in emitters.values():player.stop()
	elapsed=0.
	scan=0.
	due={"trade":2.2,"coins":5.,"wings":14.,"forge":4.}
	for key in layers:targets[key]=0.

func cue(key,clip,point,db,wait_time,pitch=1.):
	var player=emitters[key]
	player.global_position=point
	player.stream=clips[clip]
	player.pitch_scale=pitch
	player.volume_db=db
	player.play()
	due[key]=elapsed+wait_time
	if testing:
		heard[key]=true
		print("Ambient ",key," ",clip," at ",point)

func update(sim,dt):
	elapsed+=dt
	scan-=dt
	if scan<=0.:
		scan=.25
		survey(sim)
	# Leave space for an audible foreground conversation, including its pauses.
	var speaking=sim.night.speech.playing
	var duck=.45 if speaking else (.51 if emitters.trade.playing else 1.)
	for key in layers:
		var layer=layers[key]
		var goal=targets[key]*duck
		if not layer.playing:
			if goal<=.0001:continue
			layer.volume_db=-70.
			layer.play(rng.randf()*layer.stream.get_length())
		var gain=lerpf(db_to_linear(layer.volume_db),goal,1.-exp(-dt*(10. if duck<1. else 2.)))
		layer.volume_db=linear_to_db(maxf(gain,.00001))
		if gain<.0001 and goal==0.:layer.stop()
	if emitters.trade.playing:
		emitters.trade.volume_db=move_toward(emitters.trade.volume_db,-28. if speaking else TRADE_DB,dt*90.)

func survey(sim):
	var town=sim.town
	var eye=town.cam.global_position
	var here=town.v2(eye)
	var light=smoothstep(305.,395.,sim.time)*(1.-smoothstep(1065.,1170.,sim.time))
	var tree=null
	var distance=34.
	for site in town.tree_sites:
		var p=Vector2(site[0],site[1])
		var d=here.distance_to(p)
		if d<distance:
			distance=d
			tree=p
	var canopy=1.-smoothstep(5.,34.,distance)
	targets.birds=light*(.037+.108*canopy)
	targets.crickets=(1.-light)*(.045+.063*canopy)
	var shore=INF
	for line in sim.dock_lines:
		shore=minf(shore,here.distance_to(Geometry2D.get_closest_point_to_segment(here,line[0],line[1])))
	targets.water=.16*(1.-smoothstep(4.,18.,shore))
	var sellers=[]
	var buyers=[]
	var market=0.
	var forge=null
	for p in sim.active:
		if p.travel:continue
		if p.job=="Smith" and p.act=="Working" and p.room>=0:
			var entry=town.entrances[p.room]
			var site=entry.origin+entry.basis.z*.35+Vector3.UP
			if site.distance_to(eye)<13.:forge=site
		if p.in_house:continue
		if p.act=="Selling":
			var d=here.distance_to(p.target)
			market+=1.-smoothstep(5.,23.,d)
			if d<13.:sellers.append(p)
		if p.act=="Buying" and here.distance_to(p.target)<10.:buyers.append(p)
	targets.market=.145*minf(1.,market/3.)
	if light<.45:return
	if elapsed>=due.wings and canopy>.62:
		cue("wings","wings",Vector3(tree.x,4.,tree.y),-15.,rng.randf_range(43.,86.),rng.randf_range(.94,1.08))
	if forge!=null and elapsed>=due.forge:
		cue("forge","hammer"+str(rng.randi_range(0,2)),forge,-16.,rng.randf_range(3.,9.),rng.randf_range(.93,1.07))
	if sellers.is_empty() or sim.night.speech.playing:return
	if elapsed>=due.trade:
		for p in sellers:
			if sellers.size()>1 and p.id==last_seller:continue
			var source=sim.night.speech.head(p,sim.actors[p.id])
			if not sim.night.speech.clear_path(sim,eye,source):continue
			phrase=(phrase+rng.randi_range(1,4))%5
			cue("trade",p.voice+str(phrase),source,TRADE_DB,rng.randf_range(17.,31.),p.voice_pitch)
			last_seller=p.id
			return
	if elapsed>=due.coins and not emitters.trade.playing:
		for buyer in buyers:
			for seller in sellers:
				if seller.target.distance_to(buyer.target)>3.:continue
				var point=sim.actors[buyer.id].global_position+Vector3.UP*1.12
				if not sim.night.speech.clear_path(sim,eye,point):continue
				cue("coins","coins",point,-13.,rng.randf_range(10.,24.))
				return

func verify():
	var sim=get_parent().get_parent()
	while not sim.street_ready:await get_tree().process_frame
	var town=sim.town
	var recording=AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,recording)
	recording.set_recording_active(true)
	var peak=-200.
	var start=sim.time
	while sim.time<start+2.25:
		await get_tree().process_frame
		peak=maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))
	recording.set_recording_active(false)
	var sample=recording.get_recording()
	var result=sample.save_to_wav(OS.get_environment("AP_CAPTURE")+"/.local/storm-market.wav")
	print("Market mix ",targets," peak ",peak," saved ",result)
	assert(heard.has("trade") and heard.has("coins") and layers.market.playing and layers.birds.playing and peak<0. and result==OK)
	heard.clear()
	town.start_view(1)
	sim.seek(600.)
	await get_tree().create_timer(.75).timeout
	print("West road ",targets)
	assert(targets.market==0.)
	town.start_view(2)
	sim.seek(600.)
	await get_tree().create_timer(.75).timeout
	print("Dock mix ",targets)
	assert(layers.water.playing and targets.water>.1)
	for person in sim.people:
		if person.job!="Smith" or person.act!="Working" or person.travel or person.room<0:continue
		town.player.position=town.entrances[person.room]*Vector3(0.,.91,2.)
		sim.seek(600.)
		due.forge=0.
		await get_tree().create_timer(.7).timeout
		break
	assert(heard.has("forge"))
	town.start_view(0)
	sim.seek(600.)
	due.wings=0.
	await get_tree().create_timer(.6).timeout
	assert(heard.has("wings"))
	sim.seek(1360.)
	await get_tree().create_timer(.75).timeout
	print("Night mix ",targets)
	assert(layers.crickets.playing and not layers.birds.playing and not layers.market.playing)
	town.player.position=town.entrances[7]*Vector3(0.,.91,-1.2)
	await get_tree().create_timer(.3).timeout
	print("Interior audio test in home ",town.room_id)
	assert(town.room_id==7)
	for player in layers.values()+emitters.values():assert(not player.playing)
	town.start_view(0)
	await get_tree().create_timer(.3).timeout
	assert(layers.crickets.playing)
	for rate in [1,2,3,0]:
		sim.rate=rate
		if rate==0:town.start_view(4)
		for i in 4:await get_tree().process_frame
		for player in layers.values()+emitters.values():assert(not player.playing)
	print("Ambient checks finished")
	get_tree().quit()
