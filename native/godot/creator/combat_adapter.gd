extends Node
# Single live character adapter. Keep gameplay, contact caches and weapons on the combat rig.
var source:Skeleton3D
var fitted:Skeleton3D
var pairs=[]
var host
var creator
var samples=0

func mount(actor,c):
	print("BIND ",actor.definition.id," ",c.body_select.selected," ",c.portrait_paused)
	if actor.definition.id!="rowan-fighter" or c.body_select.selected!=0 or c.portrait_paused:return false
	source=actor.skeleton
	fitted=c.parts.Gathered.get_parent()
	for i in fitted.get_bone_count():
		var j=source.find_bone(fitted.get_bone_name(i))
		if j<0 and fitted.get_bone_name(i)=="Head":j=source.find_bone("Head_2")
		if j<0:continue
		var correction=fitted.get_bone_rest(i)*source.get_bone_rest(j).affine_inverse()
		pairs.append([i,j,correction])
	print("pair count ",pairs.size())
	if pairs.size()!=source.get_bone_count():return false
	host=actor
	creator=c
	for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
		var parent=mesh
		while parent!=actor.model and not parent.has_meta("workshop_equipment"):parent=parent.get_parent()
		if parent==actor.model:mesh.hide()
	c.player.pause()
	c.player.active=false
	c.actor.reparent(actor,false)
	c.actor.rotation=Vector3.ZERO
	c.actor.scale=actor.model.scale
	c.actor.show()
	for key in ["Sword","Shield","Offhand"]:
		if c.parts.has(key):c.parts[key].hide()
	c.set_process(false)
	process_priority=10
	_process(.016)
	return true

func _process(delta):
	if not is_instance_valid(host) or not is_instance_valid(creator):return
	creator.actor.position=host.model.position
	for pair in pairs:
		fitted.set_bone_pose(pair[0],pair[2]*source.get_bone_pose(pair[1]))
	fitted.force_update_all_bone_transforms()
	creator._process(delta)
	samples+=1
