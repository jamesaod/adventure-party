extends RefCounted
# Remaps select existing vertices of the fitted mesh. Saves only ever store
# the face and cut choices. A refit creates a new mesh and invalidates its cache.
const DIR="res://creator/detail/"

static func key(c,src):
	if src==c.fitted_head:return "face%d"%c.current
	if src==c.parts.FieldSideBraid:return "cut0_14"
	if src==c.parts.BriarPony:return "cut0_15"
	if src==c.locks:
		var cut=8 if c.body_select.selected==0 and c.cut==15 and src.get_meta("under_hat",false) else c.cut
		return "cut%d_%d"%[c.body_select.selected,cut]
	return ""

static func combat(c,src):
	# Preview and assembled units share the fitted portrait hair, including tied cuts.
	if src!=c.fitted_head:return src.mesh
	var tag=key(c,src)
	var mesh=src.mesh
	var cache=mesh.get_meta("combat_detail",null) if mesh.has_meta("combat_detail") else null
	if cache and cache[0]==tag:return cache[1]
	var reduced=make_reduced(mesh,tag)
	if reduced==null:
		push_warning("Missing or outdated combat geometry for "+tag)
		return mesh
	mesh.set_meta("combat_detail",[tag,reduced])
	return reduced

static func make_reduced(mesh,tag):
	var path=DIR+tag+".bin"
	if not FileAccess.file_exists(path):return null
	var map=FileAccess.get_file_as_bytes(path).to_int32_array()
	if map.is_empty() or map[0]!=mesh.get_surface_count():return null
	var result=ArrayMesh.new()
	for i in mesh.get_blend_shape_count():result.add_blend_shape(mesh.get_blend_shape_name(i))
	result.blend_shape_mode=mesh.blend_shape_mode
	var offset=1
	for s in mesh.get_surface_count():
		if offset+4>map.size():return null
		var n=map[offset]
		var count=map[offset+1]
		var keep=map[offset+2]
		var total=map[offset+3]
		offset+=4
		if n!=mesh.surface_get_array_len(s) or count!=mesh.surface_get_array_index_len(s):return null
		if keep<1 or total<3 or total%3 or offset+keep+total>map.size():return null
		var ids=map.slice(offset,offset+keep)
		offset+=keep
		var indices=map.slice(offset,offset+total)
		offset+=total
		for id in ids:
			if id<0 or id>=n:return null
		for id in indices:
			if id<0 or id>=keep:return null
		var a=mesh.surface_get_arrays(s)
		repack(a,n,ids)
		a[Mesh.ARRAY_INDEX]=indices
		var shapes=mesh.surface_get_blend_shape_arrays(s)
		for shape in shapes:repack(shape,n,ids)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,{},mesh.surface_get_format(s))
	return result

static func repack(a,n,ids):
	for slot in Mesh.ARRAY_INDEX:
		var values=a[slot]
		if values==null or values.is_empty():continue
		var stride=values.size()/n
		var out=values.slice(0,ids.size()*stride)
		if stride==1:
			for i in ids.size():out[i]=values[ids[i]]
		else:
			for i in ids.size():
				var p=ids[i]*stride
				for j in stride:out[i*stride+j]=values[p+j]
		a[slot]=out
