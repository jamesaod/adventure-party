extends CanvasLayer
## Selection is a resident ID. Actor nodes are pooled and may change owners.
const CREAM=Color("f8ebd2")
const GOLD=Color("ebbe79")
const MINT=Color("9addc9")
const SECOND=Color("b8c7d1")
var sim
var town
var panel=PanelContainer.new()
var stack=VBoxContainer.new()
var search=LineEdit.new()
var pin=Label.new()
var visit
var sight_tick=0.
var clear_sight=false
var hits=ItemList.new()
var name_line
var trade
var personality
var current
var location
var why
var next
var routine
var household
var clock
var index_line
var keyboard_pick=false
var links=[]
var selected=-1
var down=Vector2.ZERO
var pressed=false
var pending=null
var elapsed=0.

func box(color,border):
	var style=StyleBoxFlat.new()
	style.bg_color=Color(color)
	style.border_color=Color(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(8)
	return style

func label(text_value,size,color,parent=stack):
	var field=Label.new()
	field.text=text_value
	field.add_theme_font_size_override("font_size",size)
	field.add_theme_color_override("font_color",color)
	field.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field

func button(parent,caption,action):
	var btn=Button.new()
	btn.text=caption
	btn.focus_mode=Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size",14)
	btn.add_theme_stylebox_override("normal",box("1e3541","385361"))
	btn.add_theme_stylebox_override("hover",box("2b4956","70bfae"))
	btn.add_theme_color_override("font_color",CREAM)
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn

func section(title):
	var bar=HBoxContainer.new()
	stack.add_child(bar)
	var text=label(title,12,GOLD,bar)
	text.autowrap_mode=TextServer.AUTOWRAP_OFF
	text.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var rule=HSeparator.new()
	rule.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(rule)
	return text

func setup(population):
	sim=population
	town=sim.town
	layer=5
	pin.text="▼"
	pin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pin.add_theme_color_override("font_color",GOLD)
	pin.add_theme_constant_override("outline_size",4)
	pin.add_theme_font_size_override("font_size",17)
	pin.hide()
	add_child(pin)
	add_child(panel)
	panel.add_theme_stylebox_override("panel",box("101e28fa","9b8057"))
	var outer=VBoxContainer.new()
	panel.add_child(outer)
	var head=HBoxContainer.new()
	outer.add_child(head)
	label("RESIDENT",14,GOLD,head)
	clock=label("",14,SECOND,head)
	clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button(head,"Close",close)
	search.placeholder_text="Find by name, trade or house number"
	search.clear_button_enabled=true
	search.add_theme_font_size_override("font_size",14)
	outer.add_child(search)
	search.text_changed.connect(results)
	search.text_submitted.connect(func(_q):if hits.item_count>0:choose(0))
	hits.hide()
	hits.custom_minimum_size.y=116
	hits.add_theme_font_size_override("font_size",13)
	hits.item_clicked.connect(func(index,_point,key):if key==MOUSE_BUTTON_LEFT:choose(index))
	outer.add_child(hits)
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",6)
	scroll.add_child(stack)
	name_line=label("",24,CREAM)
	trade=label("",14,SECOND)
	personality=label("",14,MINT)
	section("NOW")
	current=label("",19,MINT)
	location=label("",14,SECOND)
	section("WHY")
	why=label("",15,CREAM)
	section("UP NEXT")
	next=label("",15,CREAM)
	routine=label("",13,SECOND)
	household=section("HOUSEHOLD")
	for j in 3:
		var b=button(stack,"",follow.bind(j))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text=true
		links.append(b)
	var nav=HBoxContainer.new()
	outer.add_child(nav)
	button(nav,"‹  Prev",step.bind(-1))
	visit=button(nav,"Visit home",visit_home)
	var index=label("",13,SECOND,nav)
	index_line=index
	index.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button(nav,"Next  ›",step.bind(1))
	get_viewport().size_changed.connect(resize)
	resize()
	panel.hide()

func resize():
	var size=get_viewport().get_visible_rect().size
	panel.size=Vector2(minf(364.,size.x-20.),minf(685.,size.y-96.))
	panel.position=Vector2(size.x-panel.size.x-14.,80.)

func results(value):
	hits.clear()
	var term=value.strip_edges().to_lower().trim_prefix("#")
	hits.visible=not term.is_empty()
	if term.is_empty():return
	for p in sim.people:
		if term.is_valid_int():
			if int(term)!=int(p.home):continue
		elif not (p.title+" "+p.job).to_lower().contains(term):continue
		hits.add_item("%s   ·   %s   ·   #%d"%[p.title,p.job,p.home])
		hits.set_item_metadata(hits.item_count-1,p.id)
	if hits.item_count==0:
		hits.add_item("No matching residents")
		hits.set_item_disabled(0,true)

func choose(i):
	if not hits.is_item_disabled(i):inspect_id(hits.get_item_metadata(i))

func visit_home():
	var id=int(sim.people[selected].home)
	var entry=sim.world.entries[id]
	var pt=sim.points[int(entry[0])]
	town.start_view(3)
	town.player.position=Vector3(pt.x,.91,pt.y)
	town.yaw=atan2(entry[3],entry[4])
	town.pitch=-.12
	search.release_focus()
	sim.night.reset_sound()
	sim.refresh()

func step(delta):
	inspect_id(posmod(selected+delta,sim.people.size()))

func follow(j):
	inspect_id(links[j].get_meta("id"))

func inspect_id(id):
	selected=id
	clear_sight=false
	sight_tick=0.
	search.release_focus()
	search.clear()
	hits.hide()
	panel.show()
	stack.get_parent().scroll_vertical=0
	update_readout()

func close():
	selected=-1
	pin.hide()
	search.release_focus()
	panel.hide()
	pending=null
	pressed=false

func typing():
	return panel.visible and search.has_focus()

func handle(e):
	if e is InputEventKey and e.pressed:
		if selected>=0 and e.keycode==KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
			return true
		if typing():return true
		if not e.echo and e.keycode==KEY_I:
			if selected>=0:close()
			else:
				keyboard_pick=true
				pending=get_viewport().get_visible_rect().size*.5
			return true
	if e is InputEventMouse:
		var over=panel.visible and panel.get_global_rect().has_point(e.position)
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				pressed=not over
				down=e.position
				if pressed:search.release_focus()
			else:
				if pressed and not over and down.distance_to(e.position)<5.:
					keyboard_pick=false
					pending=e.position
				pressed=false
				town.drag=false
		if e is InputEventMouseMotion and pressed and e.position.distance_to(down)>=5.:pressed=false
		if over:
			town.drag=false
			return true
	return false

func head_point(body):
	return body.to_global(body.get_bone_global_pose(sim.cast.indices.Head).origin)

func visible_head(point):
	var camera=town.cam
	var projected=camera.unproject_position(point)
	var query=PhysicsRayQueryParameters3D.create(camera.project_ray_origin(projected),point)
	query.exclude=[town.player.get_rid()]
	return town.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _physics_process(_dt):
	if selected>=0 and sim.actors.has(selected):
		sight_tick-=_dt
		if sight_tick<=0.:
			sight_tick=.1
			clear_sight=visible_head(head_point(sim.actors[selected]))
	else:
		clear_sight=false
		sight_tick=0.
	if pending==null:return
	var cursor=pending
	pending=null
	var camera=town.cam
	var score=INF
	var found=-1
	for id in sim.actors:
		var body=sim.actors[id]
		if not body.visible:continue
		var a=head_point(body)
		var b=body.to_global(body.get_bone_global_pose(sim.cast.indices.Hips).origin)
		if camera.is_position_behind(a) or camera.is_position_behind(b):continue
		var top=camera.unproject_position(a)
		var hip=camera.unproject_position(b)
		var nearest=Geometry2D.get_closest_point_to_segment(cursor,top,hip+(hip-top)*.92)
		var distance=nearest.distance_to(cursor)
		var radius=clampf(hip.distance_to(top)*.48,9.,105.)
		var hotkey=keyboard_pick
		if not hotkey and distance>radius:continue
		var weight=distance/radius+a.distance_to(camera.position)*.004
		if weight>=score:continue
		if not visible_head(a):continue
		score=weight
		found=id
	if found>=0:inspect_id(found)
	elif keyboard_pick:inspect_id(0)

func _process(dt):
	if selected<0:return
	pin.visible=clear_sight and sim.actors.has(selected)
	if pin.visible:
		var above=head_point(sim.actors[selected])+Vector3.UP*.28
		pin.visible=town.cam.is_position_in_frustum(above)
		if pin.visible:pin.position=town.cam.unproject_position(above)-Vector2(pin.size.x*.5,pin.size.y)
	elapsed+=dt
	if elapsed<.17:return
	elapsed=0.
	update_readout()

func stamp(minutes):
	var at=floori(fposmod(minutes,1440.))
	return "%02d:%02d"%[int(at/60),at%60]

func destination(p,event):
	var stop=sim.routes[int(event[1])][-1]
	if sim.business.by_stop.has(stop):return sim.business.by_stop[stop].name
	var building=sim.room.get(stop,-1)
	if building>=0:
		if building==p.home:return "Home #%d"%building
		return "House #%d"%building
	match event[2]:
		"Buying","Selling","Chatting":return "Market"
		"Unloading","Fishing":return "Wharf"
		"Patrolling":return "Watch post"
	return "Street"

func activity(p):
	if p.greeting!=null:
		match sim.street.action(p):
			"Nod":return "Nodding in passing"
			"Wave":return "Waving in passing"
			"Chat":return "Speaking" if sim.social.speaker(p,sim.time*6.) else "Listening"
	if p.exchange!=null and not p.exchange.meal:
		return "Speaking" if sim.social.speaker(p,sim.time*6.) else "Listening"
	if p.travel:return "Walking to "+destination(p,p.day[p.idx]).to_lower()
	if p.task=="" and p.routine!=null:
		if p.routine[0]=="eat":return "Waiting for "+p.act.to_lower() if (sim.time-p.begin)*6.<p.routine[1] else "After "+p.act.to_lower()
		if p.routine[0]=="sleep":return "At home"
	if p.task!="" and p.stroll and p.returning:return "Leaving the "+{"eat":"table","desk":"desk","sleep":"bedroom"}[p.task]
	if p.task!="" and p.stroll:return "Going to "+{"eat":"the table","desk":"the desk","sleep":"bed"}[p.task]
	if p.task=="sleep" and p.rest<1. and p.change>=2.65:return "Getting up" if p.returning else "Settling into bed"
	if p.task!="":return sim.Home.label(p)
	if p.apprentice and p.act=="Working":return "Learning the trade"
	return p.act

func motive(p):
	var purpose=sim.business.reason(p)
	if purpose!="" and p.greeting==null:return purpose
	if p.greeting!=null:
		var id=sim.social.partner(p)
		var tie=p.kin.get(id,p.greeting.tie).to_lower()
		var person=sim.people[id].title+" ("+tie+")"
		if p.greeting.kind=="Chat":return "Both have time to stop. Talking with "+person+"."
		return "Recognised "+person+" on the way."
	if p.exchange!=null and not p.exchange.meal:
		return "Meeting "+sim.people[sim.social.partner(p)].title+" after shopping."
	var partner=p.meal_partner.get(p.idx)
	if partner!=null:
		var other=sim.people[partner]
		var who=other.title+" ("+p.kin[partner].to_lower()+")"
		if p.task=="eat" and not p.returning and p.rest<.95:return "Meeting "+who+" for supper."
		if p.task=="eat" and p.rest>.95:
			sim.locate(other)
			if other.task=="eat" and other.rest>.95 and other.room==p.room:return "Sharing supper with "+who+"."
			return "Supper is scheduled with "+who+"."
		if (sim.time-p.begin)*6.<p.routine[1]:return "Supper is timed to eat with "+who+"."
	if p.task=="sleep":
		if p.returning and p.rest<.99:return "Getting ready for "+p.day[(p.idx+1)%p.day.size()][2].to_lower()+"."
		if p.apprentice:return "The household sets an earlier bedtime for apprentices."
		if p.job.begins_with("Watch"):return "Resting between watch shifts."
		return "This is the household’s scheduled rest period."
	if p.task=="desk":return "Using the desk during "+p.act.to_lower()+" time."
	if p.routine!=null and p.routine[0]=="eat":
		if p.task=="eat":return "A seat is reserved for "+p.act.to_lower()+"."
		if (sim.time-p.begin)*6.<p.routine[1]:return "Heading to a booked meal." if p.travel else "Waiting for a reserved seat at the table."
		return "The meal is finished. There is time before the next stop."
	match p.act:
		"Working":return "Practising the trade during a workshop shift." if p.apprentice else "Scheduled for a shift as a "+p.job.to_lower()+"."
		"Buying":return "Collecting provisions for household #%d during a reserved market slot."%p.home
		"Selling":return "Serving customers during market hours."
		"Delivering":return "Making the next delivery on the courier route."
		"Trading":return "Keeping a trade appointment at a local workshop."
		"Patrolling":return "Covering the next post on the assigned watch circuit."
		"Visiting":return "An evening visit before returning home."
		"Returning":return "Returning home after a visit." if p.travel else "At home after an evening visit."
		"Chatting":return "Meeting another shopper after a market errand."
		"Off duty":return "The watch shift has ended."
		"Housework":return "The household has set aside time for chores."
		"Fishing","Unloading":return "Assigned to a shift at the wharf."
		"Sorting":return "Organising the next deliveries."
		"Sleeping":return "Returning home to rest." if p.travel else "Between sleep and the next scheduled stop."
	return "Scheduled for "+p.act.to_lower()+"."

func upcoming(p):
	if p.travel:
		var arrival=p.begin+sim.distances[p.track][-1]/(6.*p.motion.speed)
		var greeting=p.greetings.get(p.idx)
		if greeting!=null:arrival+=greeting.delay/6.
		return stamp(arrival)+"   Arrive at "+destination(p,p.day[p.idx]).to_lower()
	if p.routine!=null:
		var job=p.routine
		var elapsed_seconds=(sim.time-p.begin)*6.
		if elapsed_seconds<job[1]:return stamp(p.begin+job[1]/6.)+"   "+{"eat":"Go to the table","desk":"Go to the desk","sleep":"Go to bed"}[job[0]]
		var back=job[2]-job[6][-1]/p.speed-(4.35 if job[0]=="sleep" else .78)
		if elapsed_seconds<back:return stamp(p.begin+back/6.)+"   "+{"eat":"Leave the table","desk":"Leave the desk","sleep":"Wake up"}[job[0]]
	var event=p.day[(p.idx+1)%p.day.size()]
	return stamp(event[0])+"   "+event[2]+"  ·  "+destination(p,event)

func update_readout():
	var p=sim.people[selected]
	sim.locate(p)
	clock.text=stamp(sim.time)
	index_line.text="%d / %d"%[selected+1,sim.people.size()]
	name_line.text=p.title
	visit.text="Visit home #%d"%p.home
	trade.text="%s   ·   Age %d   ·   Home #%d"%[p.job,p.age,p.home]
	var gait="Street chat" if p.street_step<.5 else p.motion.describe(p)
	personality.text=p.motion.temperament+("   ·   "+gait if gait!="" else "")
	current.text=activity(p)
	location.text="Task   ·   "+p.act if p.travel else destination(p,p.day[p.idx])
	if not p.travel and p.room>=0:location.text+="   ·   Floor %d"%(1+roundi((p.floor_y-.104)/town.STOREY))
	why.text=motive(p)
	next.text=upcoming(p)
	var meal=-1.
	var rest=-1.
	for key in p.routines:
		var use=p.routines[key]
		var start=p.day[int(key)][0]+(use[1]+use[6][-1]/p.speed)/6.
		if use[0]=="sleep":rest=start
		if use[0]=="eat" and (meal<0. or fposmod(sim.time-start,1440.)<fposmod(sim.time-meal,1440.)):meal=start
	routine.text="Last meal  "+(stamp(meal) if meal>=0 else "—")+"     Bedtime  "+stamp(rest)
	household.text="HOUSEHOLD   /   "+("Lives alone" if p.family.size()==1 else "%d members"%p.family.size())
	var j=0
	for id in p.family:
		if id==selected:continue
		var other=sim.people[id]
		sim.locate(other)
		var b=links[j]
		b.show()
		b.set_meta("id",id)
		b.text="%s    ·    %s, %d\n%s"%[p.kin[id],other.title,other.age,activity(other)]
		j+=1
	while j<links.size():
		links[j].hide()
		j+=1

func verify():
	var old=sim.rate
	sim.rate=3
	town.start_view(3)
	town.room_id=7
	town.player.position=Vector3(-29.34,.91,-8.24)
	var aim=Vector3(-27.32,1.14,-8.51)-town.player.position-Vector3.UP*.76
	town.yaw=atan2(-aim.x,-aim.z)
	town.pitch=asin(aim.normalized().y)
	sim.seek(1116.)
	for i in 6:await get_tree().process_frame
	var actor=sim.actors[29]
	var pixel=town.cam.unproject_position(actor.to_global(actor.get_bone_global_pose(sim.cast.indices.Head).origin))
	for press in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=pixel
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=press
		town._input(event)
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("Inspector picked ",selected," at ",pixel)
	await town.shot("inspector-table")
	assert(selected==29 and current.text=="Eating supper")
	follow(0)
	assert(selected==47)
	town.start_view(0)
	sim.seek(600.)
	var sample
	for p in sim.people:
		if p.apprentice and p.family.size()==4 and p.meal_partner.size()>0:
			sample=p
			break
	assert(sample!=null)
	var j=sample.meal_partner.keys()[0]
	var supper=sample.routines[str(j)]
	sim.seek(sample.day[j][0]+(supper[1]+supper[2])/12.)
	inspect_id(sample.id)
	assert(why.text.contains(sim.people[sample.meal_partner[j]].title))
	assert(not sim.actors.has(sample.id))
	visit_home()
	for i in 6:await get_tree().physics_frame
	assert(town.near_id==sample.home and town.room_id==-1)
	assert(sim.actors.has(sample.id))
	var mate=sample.meal_partner[j]
	assert(sim.actors.has(mate))
	print("House ",sample.home," door reached, diners ",sample.title," and ",sim.people[mate].title)
	var center=(sample.target+sim.people[mate].target)*.5
	var offset=sample.target.direction_to(sim.people[mate].target).orthogonal()*2.37
	var eye=center+offset
	town.room_id=int(sample.home)
	town.player.position=Vector3(eye.x,.91,eye.y)
	town.yaw=atan2(offset.x,offset.y)
	town.pitch=-.25
	await town.shot("inspector-family")
	sim.seek(.01)
	# The clock and routes change immediately. The actor pool applies outfits
	# on the next population process tick.
	for i in 2:await get_tree().process_frame
	update_readout()
	assert(current.text=="Sleeping")
	assert(sim.actors[sample.id].get_child(0).mesh==sim.cast.meshes["Tucked_"+sample.look[0]])
	results(str(int(sample.home)))
	assert(hits.item_count==4)
	choose(0)
	assert(sim.people[selected].home==sample.home)
	town.start_view(0)
	close()
	assert(selected==-1 and not panel.visible)
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_I
	town._input(key)
	for i in 2:await get_tree().physics_frame
	assert(selected>=0 and panel.visible)
	search.grab_focus()
	assert(typing())
	var at=sim.time
	key.keycode=KEY_N
	sim._input(key)
	assert(sim.time==at)
	search.release_focus()
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=Vector2(200,200)
	click.pressed=true
	town._input(click)
	var motion=InputEventMouseMotion.new()
	motion.position=click.position+Vector2(22,4)
	motion.relative=Vector2(22,4)
	var heading=town.yaw
	town._input(motion)
	click.pressed=false
	click.position=motion.position
	town._input(click)
	assert(pending==null and not town.drag and town.yaw!=heading)
	town.start_view(0)
	close()
	sim.rate=old
	sim.seek(600.)
	print("Inspector verified click, family, shared supper, sleep, search, keyboard and drag")
