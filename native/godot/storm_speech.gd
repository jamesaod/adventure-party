extends AudioStreamPlayer3D
## One foreground exchange at a time. Cues use simulation seconds, including
## when the inspector jumps to an encounter or a pooled body changes owner.
const ADULT_F=["Alex","Olivia","Ruby"]
const ADULT_M=["Arthur","Erik","Ryan"]
var clips={}
var last_time=-1.
var owner_id=-1
var current_event=null
var test_lines=[]
var audio_check="--street-audio-check" in OS.get_cmdline_user_args()
var last_phrase=""
var next_pass=0.
var cooldown={}

func setup(file,data,cast):
	unit_size=5.
	max_distance=15.
	if audio_check:check_walk.call_deferred()
	max_db=-3.
	for voice in data.voices:
		clips[voice]={}
		for phrase in data.voices[voice]:
			var clip=AudioStreamWAV.new()
			clip.mix_rate=int(data.rate)
			clip.format=AudioStreamWAV.FORMAT_16_BITS
			clip.data=cast.unpack(file,data.voices[voice][phrase])
			clips[voice][phrase]=clip

func reset():
	stop()
	last_time=-1.
	owner_id=-1
	current_event=null
	cooldown.clear()
	next_pass=0.
	last_phrase=""

func plan(sim,events):
	# Keep a resident's casting across the day. Prefer a different voice from
	# people they talk to, even when both are the same age and gender.
	var links={}
	for e in events:
		for id in [e.first,e.second]:
			if not links.has(id):links[id]=[]
			links[id].append(e.second if id==e.first else e.first)
	for p in sim.people:
		var female="_Female_" in p.look[0]
		var pool=ADULT_F if female else ADULT_M
		var picks=pool.duplicate()
		for id in links.get(p.id,[]):
			if id<p.id:picks.erase(sim.people[id].voice)
		if picks.is_empty():picks=pool
		p.voice=picks[(p.id*17+int(p.home)*31)%picks.size()]
		if p.apprentice:p.voice="Chloe" if female else "Justin"
		p.voice_pitch=.968+float((p.id*37+int(p.home))%65)*.001
	for e in events:
		var a=sim.people[e.first]
		var b=sim.people[e.second]
		if (e.kind=="Wave" and e.left=="Nod") or (e.kind=="Chat" and e.offset%2==1) or (e.kind=="Nod" and b.motion.expression>a.motion.expression):
			var temp=a
			a=b
			b=temp
		e.lines=[]
		var hour=e.start/360.
		var salutation="Good_Morning" if hour<12. else ("Good_Afternoon" if hour<17. else "Good_Evening")
		if hour<5.:salutation="Hello"
		var familiar=e.tie in ["Family","Market friend"]
		var warm=a.motion.temperament in ["Outgoing","Spirited"]
		if e.kind=="Nod":
			if a.motion.temperament=="Reserved" and not familiar:continue
			add_line(e,a,.14,["Hi","Good_Day","Hello"][e.offset%3],-11.)
		elif e.kind=="Wave":
			var opener="Hey" if warm or familiar else "Hello"
			if e.offset%4==0:opener=salutation
			elif e.offset%4==1 and familiar:opener="Good_To_See_You"
			var after=add_line(e,a,.08,opener,-7.)
			if b.motion.temperament!="Reserved" and b.voice!=a.voice and after<.99:
				add_line(e,b,after+.13,"Hi" if opener!="Hey" else "Hello",-8.)
		else:
			var after=add_line(e,a,.12,"Good_To_See_You" if familiar else salutation,-7.)
			if e.offset%3!=0:
				after=add_line(e,a,maxf(1.5,after+.28),"How_Are_You",-7.)
				after=add_line(e,b,after+.36,"Very_Well",-7.)
				after=add_line(e,b,after+.14,"Thanks",-8.)
			else:
				after=add_line(e,b,maxf(1.6,after+.45),"Well_Met" if familiar else "Good_To_See_You",-7.)
			after=add_line(e,a,maxf(after+.5,e.end-e.start-2.55),"See_You_Soon",-7.)
			add_line(e,b,after+.26,"Goodbye",-8.)

	# At the market the first four gesture turns follow the actual recordings.
	# Later turns keep their normal rhythm. Never loop the same small talk.
	for e in sim.social.sessions:
		if e.meal:continue
		e.lines=[]
		if e.end-e.start<10.:continue
		e.intro=[]
		var at=0.
		var opener=["Hello","Good_Day","Good_To_See_You","Well_Met"][e.offset%4]
		var lines=[opener,"Hi" if opener!="Good_Day" else "Hello","How_Are_You","Very_Well"]
		for turn in 4:
			var who=e.first if (turn+e.offset)%2==0 else e.second
			var p=sim.people[who]
			at=add_line(e,p,at+[.45,.18,.48,.2][turn],lines[turn],-7.)
			if turn==3:at=add_line(e,p,at+.18,"Thanks",-8.)
			at+=.24
			e.intro.append(at)
		if e.end-e.start>at+10.:
			var farewell=e.end-3.
			var turn=sim.social.turn(e,farewell)
			var who=e.first if (int(turn.x)+e.offset)%2==0 else e.second
			add_line(e,sim.people[who],farewell-e.start,"Goodbye",-8.)

func add_line(e,p,at,phrase,gain):
	var length=clips[p.voice][phrase].get_length()/p.voice_pitch
	e.lines.append({"who":p.id,"time":e.start+at,"phrase":phrase,"gain":gain,"length":length})
	return at+length

func head(p,body):
	return body.global_position+Vector3.UP*1.55*p.height

func clear_path(sim,a,b):
	var ray=PhysicsRayQueryParameters3D.create(a,b)
	ray.exclude=[sim.town.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func say(sim,p,cue,kind):
	var source=head(p,sim.actors[p.id])
	var listener=sim.town.cam.global_position
	if source.distance_squared_to(listener)>max_distance*max_distance:return false
	if not clear_path(sim,listener,source):return false
	owner_id=p.id
	stream=clips[p.voice][cue.phrase]
	global_position=source
	pitch_scale=p.voice_pitch
	volume_db=cue.gain+1.
	play()
	if audio_check:test_lines.append(kind)
	if audio_check:print("Heard ",kind," ",p.id," ",cue.phrase," at ",snappedf(source.distance_to(listener),.1),"m t=",snappedf(last_time,.1))
	if kind=="Street" and "--people-check" in OS.get_cmdline_user_args():test_lines.append(cue)
	return true

func update(sim):
	var clock=sim.time*6.
	var prev=last_time
	if clock<prev:reset()
	last_time=clock
	if prev<0. or clock<=prev or clock-prev>.35:return
	if playing:
		if sim.actors.has(owner_id):
			global_position=head(sim.people[owner_id],sim.actors[owner_id])
			return
		stop()
	for p in sim.active:
		var e=p.exchange
		if e==null or p.in_house or e.meal:continue
		var market=p.greeting==null
		for cue in e.lines:
			if cue.who!=p.id or cue.time<=prev or cue.time>clock:continue
			# Do not answer a question the listener never heard.
			if market:
				if cue.phrase=="Very_Well" and (current_event!=e or last_phrase!="How_Are_You"):continue
				if cue.phrase=="Thanks" and (current_event!=e or last_phrase!="Very_Well"):continue
			elif cue!=e.lines[0] and current_event!=e:continue
			if say(sim,p,cue,"Market" if market else "Street"):
				current_event=e
				last_phrase=cue.phrase
				next_pass=clock+4.
				return
	if clock>=next_pass:
		next_pass=clock+.18
		passing(sim,clock)

# The daily plan pairs acquaintances. Also allow an occasional courtesy
# between strangers who are actually approaching one another on the street.
func passing(sim,clock):
	var eye=sim.town.cam.global_position
	for walker in sim.crowd.rows:
		if walker.close.is_empty():continue
		var a=sim.people[walker.id]
		if not available(a,clock):continue
		var source=head(a,sim.actors[a.id])
		if source.distance_squared_to(eye)>81.:continue
		for other in walker.close:
			var b=sim.people[other.id]
			if not available(b,clock):continue
			var dest=head(b,sim.actors[b.id])
			var delta=sim.town.v2(dest-source)
			if delta.length_squared()>4.41 or delta.length_squared()<.64:continue
			var dir=delta.normalized()
			if a.dir.dot(dir)<.33 or b.dir.dot(dir)>-.33:continue
			if not clear_path(sim,source,dest):continue
			var speaker=b if b.motion.expression>a.motion.expression else a
			if speaker.motion.temperament=="Reserved":continue
			var phrase=["Hello","Good_Day","Hi","Hey","Well_Met"][(a.id+b.id+int(clock/10.))%5]
			if not say(sim,speaker,{"phrase":phrase,"gain":-8.},"Passing"):continue
			next_pass=clock+5.5
			cooldown[a.id]=clock+47.
			cooldown[b.id]=clock+47.
			return

func available(p,clock):
	return p.travel and not p.in_house and p.door<0 and p.exchange==null and clock>=cooldown.get(p.id,0.)

# Listen at normal speed from the default spawn. No event seek or preview.
func check_walk():
	var sim=get_parent().get_parent()
	while not sim.street_ready:await get_tree().process_frame
	var index=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,"StreetCheck")
	AudioServer.set_bus_send(index,"Master")
	bus="StreetCheck"
	var recording=AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,recording)
	recording.set_recording_active(true)
	var start=sim.time*6.
	var peak=-200.
	var mix=-200.
	var alone=-200.
	while sim.time*6.-start<16.:
		await get_tree().process_frame
		var elapsed=sim.time*6.-start
		if elapsed>9. and elapsed<18.:
			sim.town.player.move_and_collide(Vector3(-.55,0.,.95)*get_process_delta_time())
		var db=maxf(AudioServer.get_bus_peak_volume_left_db(index,0),AudioServer.get_bus_peak_volume_right_db(index,0))
		var master=maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0))
		peak=maxf(peak,db)
		mix=maxf(mix,master)
		if elapsed<5.:alone=maxf(alone,master)
	recording.set_recording_active(false)
	var sample=recording.get_recording()
	var err=sample.save_to_wav(OS.get_environment("AP_CAPTURE")+"/.local/storm-walk.wav")
	print("Normal street walk: speech peak ",peak," dB, first 5s mix ",alone," dB, full mix ",mix," dB, end ",sim.town.player.position," saved ",err)
	assert(peak> -35. and mix<0. and err==OK and test_lines.count("Market")>=4)
	# Walk the west street at the same start time, with no scripted greeting.
	sim.town.player.position=Vector3(-17.5,.91,2.)
	sim.seek(600.)
	test_lines.clear()
	peak=-200.
	while sim.time<601.5:
		await get_tree().process_frame
		sim.town.player.move_and_collide(Vector3(-.5,0.,.45)*get_process_delta_time())
		peak=maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(index,0),AudioServer.get_bus_peak_volume_right_db(index,0)))
	print("West street passing test ",test_lines," peak ",peak)
	assert("Passing" in test_lines and peak> -35.)
	get_tree().quit()

func verify(sim):
	var saved=sim.time
	var rate=sim.rate
	var count=0
	var voiced=0
	for e in sim.street.events:
		var end=e.start
		if not e.lines.is_empty():voiced+=1
		for cue in e.lines:
			assert(cue.time>=end and cue.time<e.end)
			var p=sim.people[cue.who]
			assert(clips[p.voice].has(cue.phrase))
			if e.kind=="Chat":
				sim.time=(cue.time+cue.length*.5)/6.
				sim.locate(p)
				assert(p.greeting==e and sim.social.speaker(p,sim.time*6.))
			end=cue.time+cue.length
			count+=1
	print("Speech plan ",count," lines in ",voiced," street encounters")
	sim.rate=0
	for kind in ["Wave","Chat","Nod"]:
		test_lines.clear()
		var ok=sim.street.visit(sim)
		assert(ok)
		var e=sim.street.events[sim.street.last_preview]
		var peak=-200.
		while sim.time*6.<e.end+.8:
			await sim.get_tree().process_frame
			peak=maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))
		print("Speech preview ",kind," ",test_lines.map(func(line):return line.phrase)," expected ",e.lines.size()," peak ",peak)
		assert(test_lines.size()==e.lines.size() and not test_lines.is_empty() and peak<0.)
		for i in e.lines.size():assert(test_lines[i]==e.lines[i])
		sim.seek((e.start+.3)/6.)
		assert(not playing and current_event==null)
	sim.street.last_preview=-1
	sim.street.next_kind=0
	sim.inspector.close()
	sim.town.start_view(0)
	sim.rate=rate
	sim.seek(saved)
	print("Speech checks passed")
