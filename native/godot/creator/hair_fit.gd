extends RefCounted

# Angular map centred on the crown. Rays hit the real triangles of each
# asset, including separate locks. Distances are in unscaled socket metres.
const ORIGIN=Vector3(0,.024,-.018)
const N=61
const MID=30
const STEP=.081
var directions=PackedVector3Array()
var profiles={}
var scalp=PackedFloat32Array()
var head_id=0
var originals={}

func _init():
	for y in N:
		for x in N:
			var v=Vector2(x-MID,y-MID)*STEP
			var t=v.length()
			v=v.normalized()*sin(t)
			directions.append(Vector3(v.x,cos(t),v.y) if t<2.42 else Vector3.ZERO)

func profile(mesh:Mesh,center:Vector3,scale_factor:float):
	var tree=TriangleMesh.new()
	tree.create_from_faces(mesh.get_faces())
	var radii=PackedFloat32Array()
	radii.resize(N*N)
	var origin=center+ORIGIN*scale_factor
	for i in directions.size():
		var dir=directions[i]
		if dir==Vector3.ZERO:continue
		var hit=tree.intersect_ray(origin+dir*(.205*scale_factor),-dir)
		if hit:radii[i]=maxf(0.,(hit.position-origin).dot(dir)/scale_factor)
	return radii

func clearance(hair):
	var lift=PackedFloat32Array()
	lift.resize(N*N)
	for i in lift.size():
		if hair[i]<=0. or scalp[i]<=0.:continue
		var p=ORIGIN+directions[i]*scalp[i]
		# Keep eyebrows, face, exposed ears (including elf tips) and nape free.
		if p.z>.025 and p.y<.035:continue
		if absf(p.x)>.065 and p.y<.026 and p.z>-.063:continue
		if p.y<-.060:continue
		# Reserve extra room behind the ears for narrow grooves that
		# fall between two samples, without moving the front hairline.
		var margin=.006+.003*smoothstep(.05,.09,-p.z)
		lift[i]=clampf(scalp[i]+margin-hair[i],0.,.022)
	# Carry the deepest correction across the surrounding lock, then
	# soften the boundary. This keeps the grooves between planes intact.
	for pass_id in 3:
		var prev=lift.duplicate()
		for i in range(N+1,N*N-N-1):
			if i%N==0 or i%N==N-1:continue
			var peak=maxf(maxf(prev[i-1],prev[i+1]),maxf(prev[i-N],prev[i+N]))
			var mean=(prev[i-1]+prev[i+1]+prev[i-N]+prev[i+N])*.25
			lift[i]=maxf(prev[i],peak-.0015) if pass_id<2 else lerpf(prev[i],mean,.68)
	return lift

func shift(p:Vector3,field:PackedFloat32Array)->Vector3:
	var fade=smoothstep(-.091,-.043,p.y)*(1.-smoothstep(.014,.057,p.z)*(1.-smoothstep(.019,.058,p.y)))
	if fade<=0.:return Vector3.ZERO
	var n=(p-ORIGIN).normalized()
	var uv=Vector2(n.x,n.z).normalized()*(acos(clampf(n.y,-1.,1.))/STEP)+Vector2(MID,MID)
	if uv.x<0 or uv.y<0 or uv.x>=N-1 or uv.y>=N-1:return Vector3.ZERO
	var j=int(uv.y)*N+int(uv.x)
	var f=uv-uv.floor()
	var amount=lerpf(lerpf(field[j],field[j+1],f.x),lerpf(field[j+N],field[j+N+1],f.x),f.y)
	# A second lock can hide a dipping edge from the outside ray.
	# Give those roots a thin clearance behind the ears. Limit the
	# correction to preserve ordering of the inside and outside faces.
	if p.z<-.068:
		var radius=lerpf(lerpf(scalp[j],scalp[j+1],f.x),lerpf(scalp[j+N],scalp[j+N+1],f.x),f.y)
		var gap=p.distance_to(ORIGIN)-radius
		amount=maxf(amount,clampf((.004-gap)*.80,0.,.005)*smoothstep(.068,.09,-p.z))
	return n*fade*amount

func fit(c,src:Mesh,skinned=false):
	var head=c.fitted_head.mesh
	if head_id!=head.get_instance_id():
		scalp=profile(head,c.PORTRAIT_CENTER,1.05*c.portrait_factor)
		head_id=head.get_instance_id()
	var center=c.PORTRAIT_CENTER if skinned else Vector3.ZERO
	var factor=1.05 if skinned else 1.
	var key=Vector3i(c.body_select.selected,c.cut,src.get_meta("study",0))
	if not profiles.has(key):profiles[key]=profile(src,center,factor)
	var field=clearance(profiles[key])
	if field.count(0.)==field.size() and c.cut<18:return src
	var result=ArrayMesh.new()
	for k in src.get_blend_shape_count():result.add_blend_shape(src.get_blend_shape_name(k))
	result.blend_shape_mode=src.blend_shape_mode
	for s in src.get_surface_count():
		var a=src.surface_get_arrays(s)
		var shapes=src.surface_get_blend_shape_arrays(s)
		var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var deltas=PackedVector3Array()
		for i in points.size():
			var delta=shift((points[i]-center)/factor,field)*factor
			points[i]+=delta
			if shapes.size():deltas.append(delta)
		a[Mesh.ARRAY_VERTEX]=points
		if shapes.size() and src.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:
			for shape in shapes:
				var verts=shape[Mesh.ARRAY_VERTEX]
				for i in verts.size():verts[i]+=deltas[i]
				shape[Mesh.ARRAY_VERTEX]=verts
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,{},src.surface_get_format(s)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		result.surface_set_material(s,src.surface_get_material(s))
		result.surface_set_name(s,src.surface_get_name(s))
	return result

func fit_bound(c,item):
	if not originals.has(item):originals[item]=c.zone_sources.get(item,[item.mesh])[0]
	item.mesh=fit(c,originals[item],true)
	c.zone_sources.erase(item)
	c.zones_dirty=true
