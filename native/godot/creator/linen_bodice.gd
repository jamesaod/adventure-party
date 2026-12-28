extends RefCounted
# Refine only the linen front. Topology and attributes are independent of the
# sliders. Weld positions for fitting, retaining separate UV and rig corners.
var template:Array
var pairs:Array
var corners:PackedInt32Array
var representatives:PackedInt32Array
var rings:Array
var influence:PackedFloat32Array
var moving:PackedInt32Array
var graph:PackedInt32Array

func edge(a:int,b:int)->Vector2i:
	return Vector2i(mini(a,b),maxi(a,b))

func midpoint(a:int,b:int)->int:
	var p:PackedVector3Array=template[Mesh.ARRAY_VERTEX]
	var k=p.size()
	p.append((p[a]+p[b])*.5)
	template[Mesh.ARRAY_VERTEX]=p
	pairs.append(Vector2i(a,b))
	for ch in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		var uv:PackedVector2Array=template[ch]
		uv.append((uv[a]+uv[b])*.5)
		template[ch]=uv
	var bones:PackedInt32Array=template[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=template[Mesh.ARRAY_WEIGHTS]
	var joint={}
	for base in [a*4,b*4]:
		for i in range(base,base+4):
			if weights[i]>0.:joint[bones[i]]=joint.get(bones[i],0.)+weights[i]
	var ids=joint.keys()
	ids.sort_custom(func(i,j):return joint[i]>joint[j])
	var total=0.
	for i in mini(ids.size(),4):total+=joint[ids[i]]
	for i in 4:
		bones.append(ids[i] if i<ids.size() else 0)
		weights.append(joint[ids[i]]/total if i<ids.size() else 0.)
	template[Mesh.ARRAY_BONES]=bones
	template[Mesh.ARRAY_WEIGHTS]=weights
	var tangent:PackedFloat32Array=template[Mesh.ARRAY_TANGENT]
	var t=Vector3.ZERO
	for i in [a*4,b*4]:t+=Vector3(tangent[i],tangent[i+1],tangent[i+2])
	t=t.normalized()
	tangent.append_array(PackedFloat32Array([t.x,t.y,t.z,tangent[4*a+3]]))
	template[Mesh.ARRAY_TANGENT]=tangent
	return k

func weld():
	corners.clear()
	representatives.clear()
	var keys={}
	var p:PackedVector3Array=template[Mesh.ARRAY_VERTEX]
	for i in p.size():
		var key=Vector3i((p[i]*100000.).round())
		if not keys.has(key):
			keys[key]=keys.size()
			representatives.append(i)
		corners.append(keys[key])
	graph.clear()
	for i in template[Mesh.ARRAY_INDEX]:graph.append(corners[i])

func subdivide(fine:bool):
	weld()
	var counts={}
	for i in range(0,graph.size(),3):
		for j in 3:
			var e=edge(graph[i+j],graph[i+(j+1)%3])
			counts[e]=counts.get(e,0)+1
	var indices:PackedInt32Array=template[Mesh.ARRAY_INDEX]
	var result=PackedInt32Array()
	var mids={}
	for i in range(0,indices.size(),3):
		var v=[indices[i],indices[i+1],indices[i+2]]
		var m=[-1,-1,-1]
		var count=0
		for j in 3:
			var a:int=v[j]
			var b:int=v[(j+1)%3]
			var pos:Vector3=(template[0][a]+template[0][b])*.5
			if pos.y<1.17 or pos.y>1.444 or pos.z<-.016 or absf(pos.x)>.177:continue
			if counts[edge(corners[a],corners[b])]!=2 and pos.z<.085:continue
			if fine and (pos.y<1.248 or pos.y>1.406 or pos.z<.043):continue
			var e=edge(a,b)
			if not mids.has(e):mids[e]=midpoint(a,b)
			m[j]=mids[e]
			count+=1
		# Split both triangles sharing an edge. Retain the original winding.
		if count==0:result.append_array(v)
		elif count==3:result.append_array([v[0],m[0],m[2], m[0],v[1],m[1], m[2],m[1],v[2], m[0],m[1],m[2]])
		else:
			var j=m.find(-1) if count==2 else (0 if m[0]>=0 else (1 if m[1]>=0 else 2))
			var k=(j+1)%3
			var l=(j+2)%3
			if count==1:result.append_array([v[j],m[j],v[l], m[j],v[k],v[l]])
			else:result.append_array([v[j],v[k],m[k], v[j],m[k],m[l], m[l],m[k],v[l]])
	template[Mesh.ARRAY_INDEX]=result

func prepare(data:Array,bind:PackedVector3Array):
	template=data.duplicate()
	template[0]=bind.duplicate()
	subdivide(false)
	subdivide(true)
	weld()
	var edges={}
	for i in representatives.size():rings.append([])
	for i in range(0,graph.size(),3):
		for j in 3:
			var a=graph[i+j]
			var b=graph[i+(j+1)%3]
			var key=edge(a,b)
			if not edges.has(key):
				rings[a].append(b)
				rings[b].append(a)
			edges[key]=edges.get(key,0)+1
	for i in representatives.size():
		var p:Vector3=template[0][representatives[i]]
		var w=smoothstep(1.17,1.235,p.y)*(1.-smoothstep(1.385,1.44,p.y))
		w*=smoothstep(-.014,.045,p.z)*(1.-smoothstep(.165,.177,absf(p.x)))
		for j in rings[i]:
			if edges[edge(i,j)]!=2:w=0.
		influence.append(w)
		if w>0.:moving.append(i)

# Index the actual fitted foundation in cylindrical coordinates. This keeps
# the flanks supported even when the bust extends outside the rib cage.
const CELL=.021
func foundation(body):
	var bins={}
	for id in body.surfaces.BaseTorso[1][0]:
		var p:Vector3=body.rest[id]+body.offsets[id]
		if p.z<-.01:continue
		var uv=Vector2(atan2(p.x,p.z)*.18,p.y)
		var key=Vector2i((uv/CELL).floor())
		if not bins.has(key):bins[key]=[]
		bins[key].append(Vector3(uv.x,uv.y,Vector2(p.x,p.z).length()))
	return bins

func clearance(p:Vector3,bins:Dictionary)->float:
	var u=atan2(p.x,p.z)*.18
	var key=Vector2i(floori(u/CELL),floori(p.y/CELL))
	var radius=0.
	for x in range(key.x-1,key.x+2):
		for y in range(key.y-1,key.y+2):
			var bucket=bins.get(Vector2i(x,y))
			if not bucket:continue
			for q:Vector3 in bucket:
				var dx=q.x-u
				var dy=q.y-p.y
				radius=maxf(radius,q.z+.006-46.*dx*dx-80.*dy*dy)
	return radius

func fit(body,data:Array,bind:PackedVector3Array):
	if template.is_empty():prepare(data,bind)
	var raw:PackedVector3Array=data[0].duplicate()
	var ns:PackedVector3Array=data[1].duplicate()
	for pair:Vector2i in pairs:
		raw.append((raw[pair.x]+raw[pair.y])*.5)
		ns.append((ns[pair.x]+ns[pair.y]).normalized())
	var p=PackedVector3Array()
	for i in representatives:p.append(raw[i])
	var bins=foundation(body)
	var support=PackedFloat32Array()
	support.resize(p.size())
	for i in moving:support[i]=clearance(p[i],bins)
	for iteration in 11:
		var next=p.duplicate()
		for i in moving:
			var avg=Vector3.ZERO
			for j in rings[i]:avg+=p[j]
			var v=p[i].lerp(avg/rings[i].size(),.58*influence[i])
			# Keep the neckline and lower rows ordered as the front rounds out.
			v.y=lerpf(v.y,raw[representatives[i]].y,.18)
			var radius=Vector2(v.x,v.z).length()
			if iteration<8 and radius>0. and radius<support[i]:
				var scale=lerpf(1.,support[i]/radius,influence[i])
				v.x*=scale
				v.z*=scale
			next[i]=v
		p=next
	var normals=preload("res://creator/body_fit.gd").normals(p,graph,false,false)
	for iteration in 4:
		var smoothed=normals.duplicate()
		for i in moving:
			var sum=Vector3.ZERO
			for j in rings[i]:sum+=normals[j]
			smoothed[i]=normals[i].lerp(sum.normalized(),.58*influence[i]).normalized()
		normals=smoothed
	for i in corners.size():
		var j=corners[i]
		raw[i]=p[j]
		ns[i]=ns[i].lerp(normals[j],influence[j]).normalized()
	data[0]=raw
	data[1]=ns
	for ch in [Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_INDEX]:
		data[ch]=template[ch]
