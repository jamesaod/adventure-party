extends Node3D
const Reactions=preload("res://combat_reactions.gd")
const Walk=preload("res://walk_presentation.gd")
const MovementProfiler=preload("res://combat_profiler.gd")
const Rules=preload("res://movement_rules.gd")
const ProjectileEnvironment=preload("res://projectile_environment.gd")
var landed_arrows: Array[Node3D]=[]
var projectile_random:=RandomNumberGenerator.new()
const Projectile=preload("res://projectile_timing.gd")
const Timing=preload("res://combat_timing.gd")
const Session=preload("res://combat_session.gd")
const Actor=preload("res://actor.gd")
signal status_changed(value: String)
signal busy_changed(value: bool)
var modular_units:Dictionary={}
var actors: Array=[]
var views: Dictionary={}
var ready_for_test := false
var corpse_reservations: Dictionary={}
var corpse_random:=RandomNumberGenerator.new()
var blood:Node2D
var snow_kickup:Node3D
var outlines:Node3D
var controller=Session.new()
var camera: Camera3D
var combat_camera:Node
var orbit_tween: Tween
var orbit_pivot := Vector3.ZERO
var orbit_offset := Vector3.ZERO
var orbit_basis := Basis.IDENTITY
var orbit_angle := 0.0
var orbit_target := 0.0
var overlay: MeshInstance3D
var ai = preload("res://enemy_turn_driver.gd").new()
var ai_enabled := true
var combat_started := true
func start_combat() -> void:
	if not ready_for_test or combat_started:return
	combat_started=true
	refresh()
signal combat_event(kind:String,id:String,data:Dictionary)
var audio:Node
var foot_sequence:=0
var foot_state:Dictionary={}
signal state_changed
var aim_only := false
var production_view: Node3D
var authored_view:Node3D
var outdoor_view: Node3D
var visibility_key := ""
var inspection_grid: Node3D
var lighting: Node3D

func hex_mesh(cells: Array,colors: Array,height: float) -> ArrayMesh:
	var vertices := PackedVector3Array(); var shades := PackedColorArray()
	var radius := 1.5/sqrt(3.0)*0.95
	for i in cells.size():
		var center := Rules.world(cells[i]); center=grounded_position(center); center.y+=height
		for edge in 6:
			vertices.append(center)
			for j in [edge,edge+1]:
				var angle := deg_to_rad(30+j*60)
				vertices.append(center+Vector3(cos(angle)*radius,0,sin(angle)*radius))
			shades.append_array([colors[i],colors[i],colors[i]])
	var arrays := []; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_COLOR]=shades
	var mesh := ArrayMesh.new()
	if not vertices.is_empty(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func prepare(snapshot: Dictionary,catalog: Dictionary) -> void:
	corpse_random.randomize()
	audio=preload("res://combat_audio.gd").new();add_child(audio)
	combat_event.connect(audio.event)
	add_child(preload("res://combat_damage_text.gd").new())

	if not controller.setup(snapshot,catalog):
		status_changed.emit("Deployment failed: the selected map cannot place this roster legally.")
		ready_for_test=true
		return
	lighting=preload("res://daylight.gd").new();add_child(lighting)
	var cells := preload("res://production_map.gd").cells(controller.field) if controller.field.has("cells") else Rules.disk(Vector2i.ZERO,17); var colors: Array=[]
	for p in cells:
		colors.append(Color("536742") if not controller.field.depths.has(Rules.key(p)) else Color("355e80"))
		if Rules.key(p) in controller.field.blocked: colors[-1]=Color("45414a")
	var ground := MeshInstance3D.new(); ground.mesh=hex_mesh(cells,colors,0)
	var material := StandardMaterial3D.new(); material.vertex_color_use_as_albedo=true; material.cull_mode=BaseMaterial3D.CULL_DISABLED; material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ground.material_override=material; add_child(ground)
	if controller.field.get("id")=="outdoor-field":
		ground.visible=false
		# One continuous shadow projection across the orthographic battlefield.
		for light in [lighting.sun,lighting.moon]:
			light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
		outdoor_view=preload("res://outdoor_view.gd").new(); add_child(outdoor_view); outdoor_view.prepare(controller.field)
	if controller.field.get("id")=="authored-field":
		ground.hide();authored_view=load(controller.field.scene).instantiate();add_child(authored_view)
	overlay=MeshInstance3D.new(); overlay.material_override=material; add_child(overlay)
	if controller.field.get("id")=="exploration":
		ground.hide()
		production_view=preload("res://exploration_view.gd").new()
		add_child(production_view)
		production_view.prepare(snapshot.visual)
	if controller.field.get("id")=="old-tollhouse":
		ground.visible=false
		production_view=preload("res://production_map_view.gd").new()
		add_child(production_view)
		production_view.prepare(controller.field)
	for edge in ([] if controller.field.has("cells") else controller.field.edges):
		var endpoints: PackedStringArray=edge.split(":")
		var a: PackedStringArray=endpoints[0].split(",")
		var b: PackedStringArray=endpoints[1].split(",")
		var first := Rules.world(Vector2i(int(a[0]),int(a[1])))
		var second := Rules.world(Vector2i(int(b[0]),int(b[1])))
		var barrier := MeshInstance3D.new()
		var box := BoxMesh.new(); box.size=Vector3(0.07,0.15,0.8); barrier.mesh=box
		var red := StandardMaterial3D.new(); red.albedo_color=Color("b66a48"); barrier.material_override=red
		barrier.position=(first+second)*0.5+Vector3(0,0.075,0)
		barrier.rotation.y=atan2(second.x-first.x,second.z-first.z)+PI/2
		add_child(barrier)
		preload("res://unit_outlines.gd").register_cover(barrier)
	camera=Camera3D.new(); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=37; camera.far=100.0; add_child(camera)
	camera.position=Vector3.BACK.rotated(Vector3.RIGHT,-deg_to_rad(preload("res://combat_camera.gd").CINEMATIC_DEGREES)).rotated(Vector3.UP,-PI/3.0)*Vector3(0,30,32).length(); camera.look_at(Vector3.ZERO)
	if is_instance_valid(authored_view) and not cells.is_empty():
		var lo:=Rules.world(cells[0]);var hi:=lo
		for cell in cells:
			var point:=grounded_position(Rules.world(cell));lo=lo.min(point);hi=hi.max(point)
		var middle:Vector3=(lo+hi)*0.5
		camera.position+=middle;camera.look_at(middle);orbit_pivot=middle
		camera.size=maxf(12.,(hi-lo).length()*1.15)
	combat_camera=preload("res://combat_camera.gd").new();combat_camera.view=self;add_child(combat_camera)
	var grid_layer:=Node3D.new(); add_child(grid_layer)
	inspection_grid=preload("res://inspection_hex_grid.gd").new(); grid_layer.add_child(inspection_grid)
	inspection_grid.prepare(self,cells)
	var scenes := {}
	var phase_random := RandomNumberGenerator.new()
	phase_random.seed = snapshot.config.seed
	for unit in controller.state.units:
		if not scenes.has(unit.definition_id):
			var source:Dictionary=catalog[unit.definition_id]
			scenes[unit.definition_id]=preload("res://workshop_assets.gd").load_scene(source.asset_root+source.id+".glb",source.generatedSha256) if source.has("asset_root") else load(source.get("combat_scene","res://generated/"+unit.definition_id+".glb"))
		var actor := Actor.new(); actor.name=unit.id; add_child(actor)
		actor.setup(scenes[unit.definition_id],catalog[unit.definition_id],phase_random.randf())
		if modular_units.has(unit.id):
			var adapter=preload("res://creator/combat_adapter.gd").new()
			adapter.name="CharacterAdapter"
			actor.add_child(adapter)
			if not adapter.mount(actor,modular_units[unit.id]):
				actor.remove_child(adapter)
				adapter.queue_free()
				push_warning("Unsupported modular rig, retaining catalog model")
		actor.position=grounded_position(Rules.world(Vector2i(unit.x,unit.y)))
		var facing := Rules.world(Rules.DIRS[unit.facing])
		actor.rotation.y=atan2(facing.x,facing.z)
		actors.append(actor); views[unit.id]=actor
		if is_instance_valid(authored_view):actor.ground_sampler=authored_view.elevation
		actor.foot_planted.connect(func(point:Vector3):on_foot_plant(unit.id,point))
		if is_instance_valid(outdoor_view):
			actor.ground_sampler=preload("res://outdoor_field.gd").walk_height
			outdoor_view.water_effects.register_actor(actor)
		if actors.size()%4==0:
			await get_tree().process_frame
			if not is_inside_tree() or is_queued_for_deletion(): return
	outlines=preload("res://unit_outlines.gd").new();add_child(outlines);outlines.prepare(self)
	blood=preload("res://combat_blood.gd").new();add_child(blood);blood.view=self
	snow_kickup=preload("res://snow_kickup.gd").new();add_child(snow_kickup)
	ai.view=self
	ai.enabled=ai_enabled
	add_child(ai)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion(): return
	ready_for_test=true
	refresh()
	busy_changed.emit(false)

func grounded_position(point: Vector3) -> Vector3:
	if is_instance_valid(authored_view):point.y=authored_view.elevation(point.x,point.z)
	if controller.field.get("id")=="outdoor-field": point.y=preload("res://outdoor_field.gd").walk_height(point.x,point.z)
	return point

func refresh() -> void:
	for item in controller.state.units:
		if item.get("fled",false) and views.has(item.id):views[item.id].visible=false
	if is_instance_valid(production_view):
		var signature := ""
		for item in controller.state.units: signature+="%s:%s:%s:%s;" % [item.id,item.x,item.y,str(item.alive)+str(item.get("fled",false))]
		if signature!=visibility_key:
			visibility_key=signature
			production_view.refresh(controller)
			for item in controller.state.units: views[item.id].visible=not item.get("fled",false) and (item.team=="friendly" or controller.party_sees(Vector2i(item.x,item.y)))
	var cells: Array=[]; var colors: Array=[]
	# Movement reachability is gameplay data, not a persistent battlefield overlay.
	var unit := controller.selected()
	if not unit.is_empty():
		status_changed.emit("Round %d | %s (%s) | HP %d/%d | Movement %.1f/%.1f%s\n%s" % [controller.turns.round_number,unit.combat.name,unit.team,unit.hp,unit.max_hp,unit.move-unit.spent,unit.move,(" | Shots %d | Arrows %d" % [unit.shots_remaining,unit.ammo]) if unit.combat.get("ranged")!=null else " | Select an enemy to attack",controller.last_result])
	overlay.mesh=hex_mesh(cells,colors,0.02)
	if is_instance_valid(combat_camera):combat_camera.turn_changed()
	state_changed.emit()
	ai.schedule()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		combat_camera.manual()
		camera.size=combat_camera.clamp_zoom(camera.size*(0.9 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.1))
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		combat_camera.manual()
		stop_rotation()
		var right := camera.global_basis.x; right.y=0
		var forward := right.cross(Vector3.UP)
		camera.position-=(right.normalized()*event.relative.x+forward.normalized()*event.relative.y*1.4)*camera.size/get_viewport().get_visible_rect().size.y
		return
	if not ready_for_test or not combat_started or controller.busy or ai.automated(): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
		end_turn()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var hit=terrain_pointer_hit(event.position)
		if hit==null: return
		var cell := Rules.from_world(hit)
		if controller.select_at(cell): refresh()
		else:
			for target in controller.state.units:
				if Vector2i(target.x,target.y)==cell and controller.can_attack(target):
					attack_selected(target.id)
					return
				if target.alive and not target.get("fled",false) and Vector2i(target.x,target.y)==cell: return
			if not aim_only: move_selected(cell)

func move_selected(cell: Vector2i,authored_path:Array=[]) -> void:
	if not combat_started:return
	var command := controller.move_to(cell,authored_path)
	if command.is_empty(): return
	overlay.mesh=ArrayMesh.new()
	busy_changed.emit(true)
	var actor: Node3D=views[command.actor_id]
	combat_event.emit("move_start",str(command.token),{})
	actor.set_action("move")
	var prepare_stamp:=MovementProfiler.start()
	var curves:=Walk.prepare(controller.field,controller.state.units,controller.unit_by_id(command.actor_id),command.path)
	MovementProfiler.finish("Movement / curve preparation",prepare_stamp)
	var deadline:=Time.get_ticks_usec()/1000000.0
	var completed:=deadline
	var turn_frame:Array=[-1,0.0]
	for i in range(1,command.path.size()):
		if controller.begin_movement_step(command.token,i).is_empty():
			await stop_movement(command);return
		var curve:Array=Walk.anchored(curves[i-1],actor.position)
		var clearance_stamp:=MovementProfiler.start()
		var curve_clear:=Walk.clear(controller.field,controller.state.units,controller.unit_by_id(command.actor_id),curve)
		MovementProfiler.finish("Movement / curve clearance",clearance_stamp)
		if not curve_clear:
			var from:=Walk.from_world(actor.position);var to:=Vector2(command.path[i])
			curve=[from,from+(to-from)/3,from+2*(to-from)/3,to]
		var arc:=Walk.arc(curve)
		var duration:=Timing.walk_seconds(arc.length)
		var now:=Time.get_ticks_usec()/1000000.0
		if now-completed>=0.080:deadline=now
		var carry:=clampf(now-deadline,0.0,duration)
		deadline+=duration
		var elapsed:Array=[carry]
		var tween := create_tween()
		tween.tween_method(func(seconds:float):
			if not controller.unit_by_id(command.actor_id).alive:return
			var t:=Walk.parameter(arc,seconds/duration)
			var p:=Walk.sample(curve,t)
			var tangent:=Walk.world(Walk.sample(curve,minf(1,t+0.001))-Walk.sample(curve,maxf(0,t-0.001)))
			var target_angle:=atan2(tangent.x,tangent.z)
			var delta_angle:=wrapf(target_angle-actor.rotation.y,-PI,PI)
			# Adjacent tweens can both tick in one render frame; share the turn budget.
			var frame_id:=Engine.get_process_frames()
			if turn_frame[0]!=frame_id:turn_frame[0]=frame_id;turn_frame[1]=0.0
			var turn_budget:=maxf(0.0,PI*2.5*get_process_delta_time()-float(turn_frame[1]))
			var turn_step:=clampf(delta_angle,-turn_budget,turn_budget)
			actor.rotation.y+=turn_step;turn_frame[1]+=absf(turn_step)
			elapsed[0]=seconds
			actor.position=grounded_position(Walk.world(p)),carry,duration,maxf(0.0001,duration-carry))
		var attackers:=controller.prepare_leaving_attacks(command.token,i)
		if not attackers.is_empty():await present_leaving_attacks(command,i,attackers)
		while tween.is_running():await get_tree().process_frame
		completed=Time.get_ticks_usec()/1000000.0
		if not controller.commit_movement_step(command.token,i):
			await stop_movement(command);return
		combat_event.emit("step",str(command.token)+":"+str(i),{})
		var guards:=controller.prepare_guard_attacks(command.token,i)
		if not guards.is_empty():
			await present_guard_attacks(command,i,guards)
			if not controller.unit_by_id(command.actor_id).alive:
				await stop_movement(command);return
		refresh()
	await settle_after_movement(actor)
	if not controller.finish_movement(command.token): return
	combat_event.emit("complete",str(command.token),{})
	busy_changed.emit(false)
	refresh()

func present_guard_attacks(command:Dictionary,index:int,ids:Array) -> void:
	var mover:Node3D=views[command.actor_id]
	mover.set_action("idle")
	for id in ids:
		if not controller.begin_guard_attack(command.token,index,id):continue
		var guarder:Node3D=views[id]
		var direction:=mover.position-guarder.position
		await turn_toward(guarder,mover.position)
		guarder.set_action(guarder.attack_slot())
		combat_event.emit("windup",str(command.token)+":guard:"+str(index)+":"+id,{"ranged":false})
		var timing:=Timing.attack(guarder.definition.assignments[guarder.attack_slot()],guarder.attack_slot())
		var contact:=preload("res://melee_contact.gd").plan(guarder,mover,timing.duration,timing.windup)
		timing.windup=contact.time
		await Reactions.windup(self,guarder,mover,false,timing.windup,0.)
		guarder.clock=timing.windup;guarder.sample()
		var outcome:=controller.resolve_guard_attack(command.token,index,id)
		impact_event(str(command.token)+":guard:"+str(index)+":"+id,outcome,false,id,contact.hit,contact.direction)
		if outcome.get("killed",false):begin_death(mover)
		refresh()
		var hold:=maxf(Timing.result_hold(outcome,mover.definition.assignments.death),float(outcome.get("reactionHold",0)))
		if controller.unit_by_id(id).team=="friendly":hold=maxf(hold,0.240)
		elif not outcome.get("hit",false):hold=maxf(hold,0.160)
		var recovery:=maxf(0.0,timing.duration-guarder.clock)
		if recovery>0:
			var recover:=create_tween();recover.tween_interval(recovery);await recover.finished
		if controller.unit_by_id(id).alive:guarder.set_action("idle")
		if hold>recovery:
			var pause:=create_tween();pause.tween_interval(hold-recovery);await pause.finished
	for id in ids:combat_event.emit("complete",str(command.token)+":guard:"+str(index)+":"+id,{})
	controller.finish_guard_attacks(command.token,index)
	if controller.unit_by_id(command.actor_id).alive:mover.set_action("move")

func present_leaving_attacks(command:Dictionary,index:int,ids:Array) -> void:
	var windup:=0.0
	var duration:=0.0
	var target:Node3D=views[command.actor_id]
	var contacts:Dictionary={}
	var turns:Array[Tween]=[]
	for id in ids:
		var turning:=start_turn(views[id],target.position)
		if turning!=null:turns.append(turning)
	while turns.any(func(t):return t.is_valid() and t.is_running()):await get_tree().process_frame
	for id in ids:
		var attacker:Node3D=views[id]
		var offset:=target.position-attacker.position
		await Reactions.prepare(self,attacker,target,false)
		attacker.set_action(attacker.attack_slot())
		combat_event.emit("windup",str(command.token)+":leave:"+str(index)+":"+id,{"ranged":false})
		var timing:=Timing.attack(attacker.definition.assignments[attacker.attack_slot()],attacker.attack_slot())
		var contact:=preload("res://melee_contact.gd").plan(attacker,target,timing.duration,timing.windup)
		contacts[id]=contact
		windup=maxf(windup,contact.time);duration=maxf(duration,timing.duration)
	var ordered:=ids.duplicate()
	ordered.sort_custom(func(a,b):return contacts[a].time<contacts[b].time)
	var elapsed:=0.0
	var hold:=0.0
	for id in ordered:
		var preparation:=create_tween();preparation.tween_interval(maxf(.001,contacts[id].time-elapsed))
		await preparation.finished
		elapsed=contacts[id].time
		views[id].clock=contacts[id].time;views[id].sample()
		var outcome:=controller.resolve_leaving_attack(command.token,index,id)
		if outcome.is_empty():continue
		impact_event(str(command.token)+":leave:"+str(index)+":"+id,outcome,false,id,contacts[id].hit,contacts[id].direction)
		if outcome.get("killed",false):
			var unit:=controller.unit_by_id(command.actor_id)
			target.position=grounded_position(Rules.world(Vector2i(unit.x,unit.y)))
			begin_death(target)
		hold=maxf(hold,maxf(Timing.result_hold(outcome,target.definition.assignments.death),float(outcome.get("reactionHold",0))))
		refresh()
	var recovery:=maxf(0.0,duration-windup)
	if recovery>0:
		var recover:=create_tween();recover.tween_interval(recovery);await recover.finished
	for id in ids:
		combat_event.emit("complete",str(command.token)+":leave:"+str(index)+":"+id,{})
		if controller.unit_by_id(id).alive:views[id].set_action("idle")
	if hold>recovery:
		var pause:=create_tween();pause.tween_interval(hold-recovery);await pause.finished

func settle_after_movement(actor:Node3D) -> void:
	actor.set_action("idle")
	var transition:float=actor.action_blend.duration if actor.action_blend!=null else preload("res://action_blend.gd").IDLE_DURATION
	await get_tree().create_timer(transition*3.0,false).timeout

func stop_movement(command:Dictionary) -> void:
	combat_event.emit("cancel",str(command.token),{})
	var unit:=controller.unit_by_id(command.actor_id)
	var actor:Node3D=views[command.actor_id]
	if actor.death_placement.is_empty():actor.position=grounded_position(Rules.world(Vector2i(unit.x,unit.y)))
	if unit.alive:await settle_after_movement(actor)
	elif actor.action!="death":begin_death(actor)
	if not controller.abort_movement(command.token):return
	busy_changed.emit(false);refresh()

func end_turn() -> void:
	if not ready_for_test or not combat_started: return
	if controller.end_turn(): refresh()
func attack_selected(target_id: String) -> void:
	if not combat_started:return
	var planned_flight: Dictionary={}
	var shooter:=controller.selected()
	if not shooter.is_empty() and shooter.combat.get("ranged")!=null and views.has(target_id):
		var source: Node3D=views[shooter.id]
		var receiver: Node3D=views[target_id]
		var scale_factor: float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
		var start: Vector3=source.position+Vector3.UP*maxf(0.1524,float(source.definition.height)*0.75)*scale_factor
		var end: Vector3=receiver.position+Vector3.UP*maxf(0.1524,float(receiver.definition.height)*0.75)*scale_factor
		planned_flight=Projectile.plan(start,end,Projectile.speed(str(shooter.combat.ranged)))
		if planned_flight.is_empty():return
	var command := controller.begin_attack(target_id)
	if command.is_empty(): return
	busy_changed.emit(true)
	overlay.mesh=ArrayMesh.new()
	var actor: Node3D=views[command.actor_id]
	var target: Node3D=views[command.target_id]
	var direction := target.position-actor.position
	await turn_toward(actor,target.position)
	var ranged: bool=controller.selected().combat.get("ranged")!=null
	if ranged:await combat_camera.frame_attack(command.actor_id,command.target_id)
	var slot: String=actor.attack_slot()
	actor.set_action(slot)
	var assignment: Dictionary=actor.definition.assignments[slot]
	var timing := Timing.attack(assignment,slot)
	var melee:Dictionary={}
	if not ranged:
		melee=preload("res://melee_contact.gd").plan(actor,target,timing.duration,timing.windup)
		timing.windup=melee.time
	combat_event.emit("windup",str(command.token),{"actor":weakref(actor),"ranged":ranged,"windup":timing.windup,"draw_delay":maxf(0.0,(float(assignment.get("bowTiming",{}).get("draw",assignment.start))-float(assignment.start))/float(assignment.get("speed",1)))})
	# Browser Workshop windup/release timing; preserve the continuous actor clock.
	# Result holds start at impact and overlap animation recovery.
	await Reactions.windup(self,actor,target,ranged,timing.windup,float(planned_flight.get("seconds",0)) if ranged else 0.)
	if not ranged:actor.clock=timing.windup;actor.sample()
	var prepared: Dictionary={}
	var environment_hit: Dictionary={}
	var shield_embedded:=false
	var body_hit: Dictionary=melee.get("hit",{})
	if ranged:
		# Sample the authored release instant, not a delayed frame past release.
		actor.clock=timing.windup;actor.sample()
		prepared=controller.prepare_attack_result(command.token)
		if prepared.is_empty():
			controller.resolve_attack(command.token)
			controller.finish_attack(command.token)
			Reactions.cancel(target);actor.set_action("idle");combat_event.emit("cancel",str(command.token),{});busy_changed.emit(false);refresh();return
		combat_event.emit("roll",str(command.token),{"rawRoll":prepared.get("rawRoll",0)})
		var start: Vector3=actor.projectile_release_point()
		var end: Vector3=planned_flight.end
		if prepared.hit:
			body_hit=await preload("res://projectile_hits.gd").prepare_async(target,(end-start).normalized(),projectile_random,camera,end,get_tree())
			if not body_hit.is_empty():end=body_hit.point
		if prepared.get("shieldBlocked",false) and target.equipment.has("shield"):
			end=target.equipment.shield.root.global_position
		if not prepared.hit and not prepared.get("shieldBlocked",false):
			var source_cell=controller.unit_by_id(command.actor_id)
			var target_cell=controller.unit_by_id(command.target_id)
			var distance=Rules.distance(Vector2i(source_cell.x,source_cell.y),Vector2i(target_cell.x,target_cell.y))
			var scattered=ProjectileEnvironment.scatter(start,target.position,distance,Vector4(projectile_random.randf(),projectile_random.randf(),projectile_random.randf(),projectile_random.randf()))
			environment_hit=ProjectileEnvironment.destination(start,scattered,controller.field)
			end=environment_hit.point
		planned_flight=Projectile.plan(start,end,Projectile.speed(str(controller.selected().combat.ranged)))
		if planned_flight.is_empty():
			controller.pending.resolved=true
			controller.finish_attack(command.token)
			Reactions.cancel(target);actor.set_action("idle");busy_changed.emit(false);refresh();return
		var arrow:=preload("res://projectile_visual.gd").create()
		add_child(arrow)
		arrow.position=planned_flight.start
		combat_event.emit("release",str(command.token),{})
		var trail:=preload("res://arrow_trail.gd").new();trail.name="ArrowTrail";add_child(trail)
		var defense_started:Array=[not target.reaction_defense.is_empty()]
		var body_local:=Vector3.ZERO
		if not body_hit.is_empty():
			var frame:Transform3D=target.skeleton.global_transform*target.skeleton.get_bone_global_pose(body_hit.bone) if body_hit.bone>=0 else body_hit.mesh.global_transform
			body_local=frame.affine_inverse()*body_hit.point
		var flight := create_tween()
		flight.tween_method(func(progress: float):
			if not defense_started[0] and Reactions.ranged_due(progress,planned_flight.seconds,Reactions.lead(target)):
				defense_started[0]=true
				Reactions.begin(self,actor,target,true,(1.-progress)*planned_flight.seconds)
			# Keep the contact attached to the turning defender, without delaying the flight.
			if not body_hit.is_empty():
				var frame:Transform3D=target.skeleton.global_transform*target.skeleton.get_bone_global_pose(body_hit.bone) if body_hit.bone>=0 else body_hit.mesh.global_transform
				body_hit.point=frame*body_local;planned_flight.end=body_hit.point
			elif prepared.get("shieldBlocked",false) and target.equipment.has("shield"):
				planned_flight.end=target.equipment.shield.root.global_position
			trail.update_flight(planned_flight,progress,camera)
			arrow.position=Projectile.point(planned_flight,progress)
			arrow.quaternion=Quaternion(Vector3.UP,Projectile.tangent(planned_flight,progress)),0.0,1.0,planned_flight.seconds)
		await flight.finished
		trail.queue_free()
		if not body_hit.is_empty():
			preload("res://projectile_hits.gd").embed(target,arrow,body_hit,Projectile.tangent(planned_flight,1.0))
			if is_instance_valid(outdoor_view):outdoor_view.water_effects.tint_projectile(arrow)
		elif prepared.get("shieldBlocked",false) and target.equipment.has("shield"):
			arrow.reparent(target.equipment.shield.root,true)
			shield_embedded=true
			target.embedded_arrows.append(arrow)
			if target.embedded_arrows.size()>preload("res://projectile_hits.gd").LIMIT:target.embedded_arrows.pop_front().queue_free()
		elif environment_hit.is_empty():arrow.queue_free()
		else:
			if is_instance_valid(outdoor_view):outdoor_view.water_effects.tint_projectile(arrow)
			landed_arrows.append(arrow)
			if landed_arrows.size()>256:landed_arrows.pop_front().queue_free()
			if environment_hit.kind=="water" and is_instance_valid(outdoor_view):
				outdoor_view.water_effects.emit_at(environment_hit.point,"arrow")
				arrow.position.y=preload("res://outdoor_field.gd").walk_height(arrow.position.x,arrow.position.z)+0.01
	var outcome := controller.resolve_attack(command.token)
	if ranged:combat_camera.impact(target,outcome.get("hit",false))
	impact_event(str(command.token),outcome,ranged,command.actor_id,body_hit,Projectile.tangent(planned_flight,1.0) if ranged else melee.get("direction",Vector3.ZERO),shield_embedded)
	if outcome.get("killed",false): begin_death(target)
	var hold_started:=Time.get_ticks_msec()
	var hold_seconds:=maxf(Timing.result_hold(outcome,target.definition.assignments.death),float(outcome.get("reactionHold",0)))
	refresh()
	var recovery := create_tween()
	recovery.tween_interval(maxf(0.0,timing.duration-actor.clock))
	await recovery.finished
	actor.set_action("idle")
	var hold_remaining:=hold_seconds-(Time.get_ticks_msec()-hold_started)/1000.0
	if hold_remaining>0:
		var hold:=create_tween()
		hold.tween_interval(hold_remaining)
		await hold.finished
	if not controller.finish_attack(command.token): return
	combat_event.emit("complete",str(command.token),{})
	busy_changed.emit(controller.state.phase=="finished")
	refresh()

# Camera-only orbit: combat clocks, movement and rendering remain live.
func stop_rotation() -> void:
	if orbit_tween: orbit_tween.kill()
	orbit_tween=null

func _exit_tree() -> void:
	stop_rotation()

func apply_orbit(angle: float) -> void:
	orbit_angle=angle
	camera.position=orbit_pivot+orbit_offset.rotated(Vector3.UP,angle)
	camera.basis=orbit_basis.rotated(Vector3.UP,angle)

func rotate_view(direction: int) -> void:
	if is_instance_valid(combat_camera):combat_camera.manual()
	if not ready_for_test or direction==0: return
	if not orbit_tween or not orbit_tween.is_running():
		var center := get_viewport().get_visible_rect().size*0.5
		var hit=terrain_pointer_hit(center)
		if hit==null: return
		orbit_pivot=hit
		orbit_offset=camera.position-hit
		orbit_basis=camera.basis
		orbit_angle=0.0
		orbit_target=0.0
	stop_rotation()
	orbit_target+=signi(direction)*PI/3.0
	orbit_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	orbit_tween.tween_method(apply_orbit,orbit_angle,orbit_target,0.4)



func switch_weapon(item: String,automated:bool=false) -> bool:
	if not ready_for_test or (ai.automated() and not automated) or not controller.can_switch_weapon(item):return false
	var unit:=controller.selected()
	var actor=views[unit.id]
	# Prepared mounts and clips make this synchronous: no asynchronous state gap.
	if not actor.equipment_variants.has(item):return false
	var previous: String=actor.active_weapon
	if not actor.apply_weapon(item):return false
	if not controller.switch_weapon(item):
		actor.apply_weapon(previous)
		return false
	aim_only=false
	refresh()
	return true

func impact_event(id:String,outcome:Dictionary,ranged:bool,actor_id:String,hit:Dictionary={},direction:Vector3=Vector3.ZERO,shield_embedded:bool=false) -> void:
	if outcome.is_empty():return
	outcome["reactionHold"]=Reactions.impact(self,outcome,ranged)
	if outcome.get("hit",false) and outcome.get("damage",0)>0 and views.has(outcome.target_id):
		var target:Node3D=views[outcome.target_id]
		if target.is_visible_in_tree() and views.has(actor_id) and views[actor_id].attack_slot() not in ["cast","aim-fire-spell"]:
			var point:Vector3=hit.get("point",target.global_position+Vector3.UP*0.48)
			var flash=preload("res://physical_hit.gd").new()
			add_child(flash)
			flash.global_position=point+camera.global_basis.z*0.30
	if outcome.get("damage",0)>0 and is_instance_valid(blood) and views.has(outcome.target_id):blood.emit_burst(views[outcome.target_id],false,hit,-direction if ranged else direction)
	combat_event.emit("impact",id,{"shield_embedded":shield_embedded,"outcome":outcome,"ranged":ranged,"definition_id":controller.unit_by_id(actor_id).definition_id})
	if outcome.get("killed",false):combat_event.emit("death",id,{"definition_id":controller.unit_by_id(outcome.target_id).definition_id})

func on_foot_plant(id:String,point:Vector3) -> void:
	if not ready_for_test or not is_instance_valid(outdoor_view):return
	var unit:=controller.unit_by_id(id)
	if unit.is_empty() or not unit.alive or views[id].action!="move" or not views[id].is_visible_in_tree():return
	var field=preload("res://outdoor_field.gd")
	var water:float=field.walk_depth(point.x,point.z)
	var wear:float=field.wear_at(point.x,point.z)
	var surface:=preload("res://combat_audio.gd").footstep_surface("grass",wear,0.0,water)
	if is_instance_valid(snow_kickup) and outdoor_view.snow_system.ready_field:
		var previous:Vector3=foot_state.get(id,{}).get("position",views[id].position)
		var direction:Vector3=views[id].position-previous
		if direction.length_squared()<.0001:direction=views[id].global_basis.z
		snow_kickup.emit_step(point,direction)
	foot_sequence+=1
	combat_event.emit("footstep",id+":"+str(foot_sequence),{"surface":surface,"position":point})
	foot_state[id]={"last":Time.get_ticks_msec()/1000.0,"position":views[id].position,"distance":0.0,"snow_distance":0.0,"snow_last":Time.get_ticks_msec()/1000.0}

func _process(_delta:float) -> void:
	var stamp:int=preload("res://combat_profiler.gd").start()
	_profiled_process(_delta)
	preload("res://combat_profiler.gd").finish("Battlefield / update",stamp)

func _profiled_process(_delta:float)->void:
	if not ready_for_test or not is_instance_valid(outdoor_view):return
	# Original water fallback: .45 authored distance; suppress for .25s after a plant.
	for actor in actors:
		var id:String=actor.name
		if actor.action!="move":foot_state.erase(id);continue
		var record:Dictionary=foot_state.get(id,{"last":-INF,"position":actor.position,"distance":0.0})
		var moved:float=Vector2(actor.position.x-record.position.x,actor.position.z-record.position.z).length()/preload("res://render_scale.gd").AUTHORED_TO_WORLD
		record.position=actor.position;foot_state[id]=record
		# Some authored gaits never cross the foot-plant threshold. Emit from the
		# lowest current foot brush after real travel, including dragging in snow.
		if moved<2.0 and actor.is_visible_in_tree() and is_instance_valid(snow_kickup) and outdoor_view.snow_system.ready_field:
			record.snow_distance=float(record.get("snow_distance",0.0))+moved
			if record.snow_distance>=0.35 and Time.get_ticks_msec()/1000.0-float(record.get("snow_last",-INF))>=0.18:
				var contacts:Array=actor.snow_contacts()
				var foot:Dictionary={}
				for contact in contacts:
					if foot.is_empty() or contact.clearance<foot.clearance:foot=contact
				if not foot.is_empty() and foot.clearance<0.12:
					snow_kickup.emit_step(Vector3(foot.x,actor.position.y,foot.z),actor.global_basis.z)
				record.snow_distance=0.0;record.snow_last=Time.get_ticks_msec()/1000.0
		if moved>2:record.distance=0.0;continue
		if Time.get_ticks_msec()/1000.0-record.last<0.25:record.distance=0.0;continue
		if preload("res://outdoor_field.gd").walk_depth(actor.position.x,actor.position.z)<=0.002:continue
		record.distance+=moved
		if record.distance>=0.45:on_foot_plant(id,actor.position)

func begin_death(actor:Node3D) -> void:
	if not actor.death_placement.is_empty():return
	actor.selected_death_slot=""
	actor.death_random=corpse_random.randf
	var Placement=preload("res://corpse_placement.gd")
	var center:Vector2=Placement.to_source(actor.position)
	var height:float=actor.definition.height
	var clear=func(a:Vector2,b:Vector2)->bool:
		return Placement.clear_path(controller.field,height,a,b)
	var angle:=corpse_random.randf_range(-PI,PI)
	# Select once before measuring the authored final fall, including its root offset.
	actor.set_action("death")
	var body:Dictionary=Placement.footprint(actor.get_meta("death_support",[]),actor.rotation.y+angle)
	var living:Array=[]
	for unit in controller.state.units:
		if unit.alive and views.has(unit.id) and views[unit.id]!=actor:
			living.append({"center":Placement.to_source(views[unit.id].position),"cell":Vector2i(unit.x,unit.y),"radius":Placement.radius(float(views[unit.id].definition.height))})
	var preferred=func(root_position:Vector2,body_center:Vector2,body_radius:float)->bool:
		for unit in living:
			if Rules.from_world(Placement.to_world(root_position))==unit.cell:return false
			var delta:Vector2=body_center-unit.center;delta.y/=Placement.SQUASH
			if delta.length()<body_radius+unit.radius:return false
		return true
	var offset:Vector2=Placement.place(center,body,corpse_reservations.values(),corpse_random.randf,clear,preferred)
	# A narrow crossing may require a different facing for the same death clip.
	var initial_angle:=angle
	for turn in range(1,12):
		if offset.is_finite():break
		angle=wrapf(initial_angle+turn*PI/6.,-PI,PI)
		body=Placement.footprint(actor.get_meta("death_support",[]),actor.rotation.y+angle)
		offset=Placement.place(center,body,corpse_reservations.values(),corpse_random.randf,clear,preferred)
	if not offset.is_finite():offset=Vector2.ZERO
	corpse_reservations[actor.get_instance_id()]={"center":center+offset+body.shift,"radius":body.radius}
	var start:Vector3=actor.position;var yaw:float=actor.rotation.y
	var end:Vector3=grounded_position(Placement.to_world(center+offset))
	var tilt:=Quaternion.IDENTITY
	if actor.ground_sampler.is_valid():
		var span:float=maxf(12,Placement.radius(height)*0.8)
		var dx:Vector3=Placement.to_world(Vector2(span,0));var dz:Vector3=Placement.to_world(Vector2(0,span*Placement.SQUASH))
		var gx:float=(actor.ground_sampler.call(end.x+dx.x,end.z)-actor.ground_sampler.call(end.x-dx.x,end.z))/(2*dx.x)
		var gz:float=(actor.ground_sampler.call(end.x,end.z+dz.z)-actor.ground_sampler.call(end.x,end.z-dz.z))/(2*dz.z)
		tilt=Quaternion(Vector3.UP,Vector3(-gx,1,-gz).normalized())
	# Compute support against the final pose/location, then interpolate only presentation.
	actor.position=end;actor.quaternion=tilt*Quaternion(Vector3.UP,yaw+angle);actor.set_action("death")
	actor.death_placement={"start":start,"end":end,"yaw":yaw,"angle":angle,"tilt":tilt}
	actor.sample()
	if is_instance_valid(blood):blood.emit_burst(actor,true)
	if is_instance_valid(outdoor_view) and is_instance_valid(outdoor_view.stream_sediment):outdoor_view.stream_sediment.watch_fall(actor)

# Presentation-only shortest-arc turn; action budgets and windup/release stay unchanged.
func turn_toward(actor:Node3D,point:Vector3)->void:
	var turn:=start_turn(actor,point)
	if turn!=null:await turn.finished

func start_turn(actor:Node3D,point:Vector3,max_seconds:float=.45)->Tween:
	var offset:=point-actor.position
	if Vector2(offset.x,offset.z).length_squared()<0.000001:return null
	var start:float=actor.rotation.y
	var difference:=wrapf(atan2(offset.x,offset.z)-start,-PI,PI)
	if absf(difference)<0.001:return null
	var turn:=create_tween()
	turn.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var duration:float=minf(max_seconds,clampf(absf(difference)/PI*0.45,0.08,0.45))
	if actor.turn_layer!=null:
		var token:int=actor.turn_layer.begin(difference)
		turn.tween_method(func(t:float):actor.turn_layer.update_turn(t,start,difference,token),0.,1.,duration)
	else:turn.tween_property(actor,"rotation:y",start+difference,duration)
	return turn

# Only the optional contour trial changes pointer projection; hex rules stay 2D.
func terrain_pointer_hit(screen:Vector2)->Variant:
	var origin:=camera.project_ray_origin(screen);var direction:=camera.project_ray_normal(screen)
	var hit=Plane(Vector3.UP,0).intersects_ray(origin,direction)
	if hit!=null and is_instance_valid(authored_view):
		for i in 6:
			hit=Plane(Vector3.UP,authored_view.elevation(hit.x,hit.z)).intersects_ray(origin,direction)
			if hit==null:return null
		return hit
	if hit==null or controller.field.get("id")!="outdoor-field":return hit
	for i in 6:
		hit=Plane(Vector3.UP,preload("res://outdoor_field.gd").walk_height(hit.x,hit.z)).intersects_ray(origin,direction)
		if hit==null:return null
	return hit
