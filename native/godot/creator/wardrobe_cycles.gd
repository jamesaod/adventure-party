extends RefCounted
# Keep the skirt and overlying cloak on one pose sample.
var active=[]
var live_count=0
var replay_count=0
var last_kind=""

func release_overrides():
	for obj in active:
		for i in obj.get_surface_override_material_count():
			obj.set_surface_override_material(i,null)
	active.clear()

func sample(c,dt):
	var robe=c.long_cloth
	var gate=c.travel_cloak
	var wizard=c.gear.get("Torso")=="WizardRobe"
	var kind="wizard" if wizard else ("standard" if gate.visible and c.gear.get("Torso")!="LinenDress" else "")
	if last_kind!=kind:
		gate.prior_clip=""
		last_kind=kind
	if kind=="":return []
	if not gate.motion_ready(c,dt) or c.parts.SylvanCloak.get_meta("force_live",false):return []
	var sex=c.body_select.selected
	var action=c.pose.selected
	var bank=gate.load_cycle(sex,action,kind)
	if bank.is_empty() or bank.clip!=str(c.player.assigned_animation) or not is_equal_approx(bank.duration,c.player.current_animation_length):return []
	if wizard and c.gear.get("Boots","")!=bank.boots:return []
	for key in c.zones[sex]:
		if c.zones[sex][key]!=bank.zones.get(key,null):return []
	var phase=clampf(c.player.current_animation_position/bank.duration,0.,1.)
	if action==5 and phase>.78:return []
	var n=bank.frames.size()
	var index=roundi(phase*(n-1 if action==5 else n))%n
	var frame=bank.frames[index]
	if bank.meshes[index]==null:
		var meshes=[]
		for layer in bank.layout.size():
			var out=ArrayMesh.new()
			for i in bank.layout[layer].size():
				var a=bank.layout[layer][i][0].duplicate()
				a[0]=frame[layer][i][0]
				a[1]=frame[layer][i][1]
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			meshes.append(out)
			frame[layer]=null
		bank.meshes[index]=meshes
	return [bank.meshes[index],bank.layout,frame[2] if wizard else null]

func update(c,dt):
	var gate=c.travel_cloak
	var arc=c.parts.ArcaneMantle
	var robe=c.long_cloth
	var cached=sample(c,dt)
	if cached.is_empty():
		if not active.is_empty():
			release_overrides()
			gate.last=Vector3.ZERO
			arc.last=Vector3.ZERO
			robe.springs.clear()
		if last_kind!="":live_count+=1
		robe.update(c,dt)
		return
	replay_count+=1
	var wizard=last_kind=="wizard"
	var cape=arc if wizard else gate
	var targets=[cape,robe.cloth] if wizard else [cape]
	if active!=targets:release_overrides()
	robe.update(c,dt,cached[2])
	var mats=[cape.wool,cape.gold,robe.linen,robe.border,robe.belt,robe.trim]
	for j in targets.size():
		var obj=targets[j]
		obj.mesh=cached[0][j]
		for i in cached[1][j].size():
			var mat=mats[cached[1][j][i][1]]
			if obj.get_surface_override_material(i)!=mat:obj.set_surface_override_material(i,mat)
	active=targets
