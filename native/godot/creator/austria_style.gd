extends RefCounted

# The Austrian head and short cut share a socket origin in portrait millimetres.
const SCALE=155.
const OFFSET=Vector3(0,-34,-7)

func fit_face(c,piece):
	var a=piece.mesh.surface_get_arrays(0)
	var raw=a[Mesh.ARRAY_VERTEX]
	for i in raw.size():raw[i]=raw[i]*SCALE+OFFSET
	a[Mesh.ARRAY_VERTEX]=raw
	var mat=piece.mesh.surface_get_material(0)
	c.finish_skin(mat)
	piece.mesh=ArrayMesh.new()
	piece.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	piece.mesh.surface_set_material(0,mat)
	c.fitted_head=piece
	c.fit_neck(piece,1,true)
	# Zone edits apply to both sides of the join later. Always start at rest.
	var base=c.parts.BaseTorso
	var prev=c.zone_sources.get(base,[])
	var torso=prev[0] if prev and base.mesh==prev[1] else base.mesh
	join_collar(piece,raw,torso.surface_get_arrays(0))
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://creator/honey_skin.gdshader")
	skin.set_shader_parameter("austria",true)
	skin.set_shader_parameter("chiseled",c.current==9)
	skin.set_shader_parameter("complexion",mat.albedo_texture)
	skin.set_shader_parameter("relief",mat.normal_texture)
	skin.set_shader_parameter("grain",c.skin_grain)
	c.honey_style.skin=skin
	piece.set_surface_override_material(0,skin)

func bearing(p):
	return fposmod(atan2(p.x,p.z+.009)+.09,TAU)
func join_collar(piece,raw,torso):
	var a=piece.mesh.surface_get_arrays(0)
	var v=a[Mesh.ARRAY_VERTEX]
	var n=a[Mesh.ARRAY_NORMAL]
	var bones=a[Mesh.ARRAY_BONES]
	var weights=a[Mesh.ARRAY_WEIGHTS]
	var uv=a[Mesh.ARRAY_TEX_UV]
	var yz=a[Mesh.ARRAY_TEX_UV2]
	var tangents=a[Mesh.ARRAY_TANGENT]
	var idx=a[Mesh.ARRAY_INDEX]
	var keep=PackedInt32Array()
	# Trace the slanted cut below the jaw across split UV islands.
	var border={}
	var canonical={}
	var mapping=[]
	for i in v.size():
		var key=(raw[i]*10000.).round()
		if not canonical.has(key):canonical[key]=i
		mapping.append(canonical[key])
	for i in range(0,idx.size(),3):
		var triangle=idx.slice(i,i+3)
		var ok=true
		for j in triangle:
			if raw[j].y+.28*raw[j].z < -116.76:ok=false
		if not ok:continue
		keep.append_array(triangle)
		for k in 3:
			var edge=Vector2i(mapping[triangle[k]],mapping[triangle[(k+1)%3]])
			if not border.erase(Vector2i(edge.y,edge.x)):border[edge]=true
	var next={}
	for edge in border:next[edge.x]=edge.y
	var first=next.keys()[0]
	for id in next:
		if bearing(v[id])<bearing(v[first]):first=id
	var top=[]
	var cur=first
	for i in next.size():
		top.append(cur)
		cur=next[cur]
	assert(cur==first and top.size()>=20 and top.size()<60)
	var reverse=bearing(v[top[1]])>bearing(v[top[-1]])
	if reverse:
		top.reverse()
		top.push_front(top.pop_back())
	var old_count=keep.size()
	var tv=torso[Mesh.ARRAY_VERTEX]
	var tn=torso[Mesh.ARRAY_NORMAL]
	var base={}
	for i in tv.size():
		if tv[i].y>1.54 and abs(tv[i].x)<.066:
			if not base.has(tv[i]):base[tv[i]]=i
			elif tn[i].y<tn[base[tv[i]]].y:base[tv[i]]=i
	var bottom=base.keys()
	bottom.sort_custom(func(p,q): return bearing(p)<bearing(q))
	assert(bottom.size()==20)
	var angles=[]
	for i in top.size():
		var p=v[top[i]]
		var mean=(v[top[(i+1)%top.size()]]+v[top[i-1]])*.5
		var q=p.lerp(mean,.34)
		q.y=lerpf(q.y,1.608-.27*q.z,.40)
		var phi=bearing(q)
		angles.append(phi)
		for j in v.size():
			if mapping[j]==top[i]:
				v[j]=q
				yz[j]=Vector2(q.y,q.z)
	while angles[0]>angles[1]:
		angles.push_back(angles.pop_front())
		top.push_back(top.pop_front())
	for u in range(1,angles.size()):assert(angles[u]>angles[u-1])
	for j in v.size():
		var p=v[j]
		var skull=smoothstep(1.576,1.636,p.y+.24*p.z)
		skull=maxf(skull,smoothstep(.042,.059,p.z))
		skull=maxf(skull,(1.-smoothstep(-.057,-.036,p.z))*smoothstep(1.60,1.626,p.y))
		var radial=Vector3(p.x,0,p.z+.006).normalized()
		var mix_n=(1.-smoothstep(1.603,1.635,p.y))*(1.-smoothstep(.042,.065,p.z))
		n[j]=n[j].lerp(radial,.79*mix_n).normalized()
		weights[4*j]=skull
		weights[4*j+1]=1.-skull
		weights[4*j+2]=0.
		weights[4*j+3]=0.
		bones[4*j]=0
		bones[4*j+1]=1
		bones[4*j+2]=2
	# Match the torso rim exactly, then blend through the neck to the skull.
	var rows=[]
	for layer in 3:
		var row=[]
		var t=layer/3.
		for j in 20:
			var q=bottom[j]
			var phi=bearing(q)
			var k=0
			while k<angles.size() and angles[k]<phi:k+=1
			var lo=angles[k-1]-(TAU if k==0 else 0.)
			var hi=angles[k%angles.size()]+(TAU if k==angles.size() else 0.)
			var to=v[top[k-1]].lerp(v[top[k%top.size()]],(phi-lo)/(hi-lo))
			var p=q.lerp(to,t)
			var radial=Vector3(q.x,0,q.z+.016).normalized()
			p-=radial*.006*sin(PI*t)
			row.append(v.size())
			v.append(p)
			n.append(tn[base[q]].lerp(radial,smoothstep(0.,.52,t)).normalized())
			uv.append(Vector2(.18,.9))
			yz.append(Vector2(p.y,p.z))
			if tangents!=null:tangents.append_array(PackedFloat32Array([radial.z,0,-radial.x,1.]))
			bones.append_array(PackedInt32Array([0,1,2,0]))
			var chest=1.-smoothstep(0.,.79,t)
			var skull=smoothstep(1.555,1.632,p.y+.24*p.z)*t
			weights.append_array(PackedFloat32Array([skull,1.-chest-skull,chest,0]))
		rows.append(row)
	for level in 2:
		for j in 20:
			var low=rows[level]
			var high=rows[level+1]
			keep.append_array(PackedInt32Array([low[j-1],low[j],high[j],high[j],high[j-1],low[j-1]]))
	# Stitch unequal loops in angular order and preserve face winding.
	var i=0
	var j=0
	while i<20 or j<top.size():
		var left=rows[2][i%20]
		var right=top[j%top.size()]
		var x=bearing(bottom[(i+1)%20])+(TAU if i==19 else 0.)
		var y=angles[(j+1)%top.size()]+(TAU if j==top.size()-1 else 0.)
		if j>=top.size() or (i<20 and x<y):
			keep.append_array(PackedInt32Array([left,rows[2][(i+1)%20],right]))
			i+=1
		else:
			keep.append_array(PackedInt32Array([left,top[(j+1)%top.size()],right]))
			j+=1
	if reverse:
		for k in range(old_count,keep.size(),3):
			var tmp=keep[k+1]
			keep[k+1]=keep[k+2]
			keep[k+2]=tmp
	var skin_coords=PackedColorArray()
	for p in v:skin_coords.append(Color(clampf(p.x*4.+.5,0.,1.),0.,0.,1.))
	a[Mesh.ARRAY_COLOR]=skin_coords
	a[Mesh.ARRAY_INDEX]=keep
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_TEX_UV2]=yz
	a[Mesh.ARRAY_TANGENT]=tangents
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_WEIGHTS]=weights
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	m.surface_set_material(0,piece.mesh.surface_get_material(0))
	piece.mesh=m
