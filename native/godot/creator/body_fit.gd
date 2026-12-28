extends RefCounted
# Shared surface normals and inverse bind updates for both creator bodies.
var bind_deltas={}

static func normals(p:PackedVector3Array,indices:PackedInt32Array,calf:bool,jersey:bool)->PackedVector3Array:
	var sums=PackedVector3Array()
	sums.resize(p.size())
	for k in range(0,indices.size(),3):
		var a=indices[k]
		var b=indices[k+1]
		var d=indices[k+2]
		var u=p[b]-p[a]
		var v=p[d]-p[a]
		var face=v.cross(u).normalized()
		var alpha=u.angle_to(v)
		var beta=(-u).angle_to(p[d]-p[b])
		sums[a]+=face*alpha
		sums[b]+=face*beta
		sums[d]+=face*(PI-alpha-beta)
	for i in sums.size():sums[i]=sums[i].normalized() if sums[i].length_squared()>0.00001 else Vector3.UP
	if calf or jersey:
		for iteration in 2:
			var ring=PackedVector3Array()
			ring.resize(p.size())
			for k in range(0,indices.size(),3):
				var a=indices[k]
				var b=indices[k+1]
				var d=indices[k+2]
				if calf and (p[a].y<.10 or p[a].y>.65):continue
				ring[a]+=sums[b]
				ring[b]+=sums[d]
				ring[d]+=sums[a]
			for i in sums.size():
				if jersey or (p[i].y>.138 and p[i].y<.545):
					sums[i]=sums[i].lerp(ring[i].normalized(),.38 if jersey else .32).normalized()
	return sums

func adjust_skin(item,animated_panels=false):
	if not item.skin:return
	if not item.has_meta("morph_original_skin"):
		item.set_meta("morph_original_skin",item.skin)
		# Only independently constructed panel skins have a live animation
		# binding. Imported outfits can share a 56-bind skin across slots.
		if animated_panels:item.set_meta("morph_original_skin",item.skin.duplicate())
	var original=item.get_meta("morph_original_skin")
	if bind_deltas.is_empty() and not animated_panels:
		item.skin=original
		return
	var sk=item.get_node(item.skeleton)
	var skin=item.skin if animated_panels else original.duplicate()
	for i in (mini(49,skin.get_bind_count()) if animated_panels else skin.get_bind_count()):
		var name=skin.get_bind_name(i)
		if not name and skin.get_bind_bone(i)>=0:name=sk.get_bone_name(skin.get_bind_bone(i))
		var pose=original.get_bind_pose(i)
		pose.origin-=pose.basis*bind_deltas.get(String(name),Vector3.ZERO)
		skin.set_bind_pose(i,pose)
	item.skin=skin
