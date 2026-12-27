extends "res://storm_dressing.gd"
## Watabou Stormbloom. Shared craft and materials from Bellwick, no ring layout.
const SCALE=.5
var entrances=[]
var leaves=[]
var building_polys=[]
var near_id=-1
var street_mesh=Batch.new()
var paths=[]
var quay=[]
var rim=[]
var square=[]
var panels=[]
var settlement={}
var junctions={}

func vec(p):return Vector3(p[0],0,p[1])
func v2(p):return Vector2(p.x,p.z)
func ring(coords):
	var points=[]
	for p in coords:points.append(Vector3(p[0]*SCALE,0,-p[1]*SCALE))
	if points[0]==points[-1]:points.pop_back()
	return points
func polygon(points):
	var a=PackedVector2Array()
	for p in points:a.append(v2(p))
	return a
func plane(points,h,col,mat):
	var ids=Geometry2D.triangulate_polygon(polygon(points))
	for j in range(0,ids.size(),3):
		var a=points[ids[j]]+U*h
		var b=points[ids[j+1]]+U*h
		var c=points[ids[j+2]]+U*h
		if (b-a).cross(c-a).y<0:quad(a,c,b,null,col,mat)
		else:quad(a,b,c,null,col,mat)

func panel_set(paint):
	frame=Transform3D.IDENTITY
	for i in 7:
		box(Vector3((i+.5)*.2,1.23,0),.197,2.26,.084,tint(paint),OAK)
	for y in [.39,1.92]:
		box(Vector3(.7,y,0),1.35,.104,.124,IRON)
		for x in [.12,.51,1.26]:box(Vector3(x,y,0),.04,.048,.146,ROCK)
	for side in [-1.,1.]:
		var handle=Vector3(1.19,1.11,.073*side)
		box(handle,.095,.166,.046,IRON)
		var pin=handle+Z*side*.049
		box(pin,.064,.064,.078,BRASS)
		var point=pin
		for i in range(1,13):
			var angle=i*TAU/12.
			var next=pin+(X*sin(angle)+U*(cos(angle)-1.))*.071
			beam(point,next,.016,BRASS,FLAT)
			point=next
	var mesh=ArrayMesh.new()
	for id in surfaces:surfaces[id].commit(mesh,materials[id])
	panels.append(mesh)
	surfaces.clear()
func entrance(id,style):
	var place_door=frame
	furnish("lamp",0,frame)
	entrances.append(place_door)
	for side in [-1,1]:
		box(X*side*.795+U*1.19,.18,2.41,.42,PALE,ST)
		box(X*side*.69+U*1.21,.065,2.35,.28,WOOD,OAK)
	box(U*2.46,1.92,.22,.45,PALE,ST)
	box(U*.09,1.71,.11,.58,ROCK,ST)
	var hinge=StaticBody3D.new()
	hinge.transform=place_door.translated_local(-X*.7)
	var leaf=MeshInstance3D.new()
	leaf.mesh=panels[style]
	leaf.scale.x=1.31/1.4
	hinge.add_child(leaf)
	var hit=CollisionShape3D.new()
	hit.shape=BoxShape3D.new()
	hit.shape.size=Vector3(1.31,2.25,.091)
	hit.position=Vector3(.655,1.22,0)
	hinge.add_child(hit)
	add_child(hinge)
	leaves.append(hinge)
	turn_door(id,false)
var plans=[]
var stairs=[]
var levels=[]
var room_id=-1
var door_motion={}
var prompt=""
var glass=Batch.new()

func partition(w,variant):
	box(U*1.51,w,3.02,.16,Color("e1c498"),LIME)
	for y in [.15,2.94]:box(U*y,w,.19,.213,WOOD,OAK)
	for x in [-1,1]:box(X*(w-.11)*.5*x+U*1.49,.125,2.99,.23,WALNUT,OAK)
	if w<1.36:return
	for side in [-1,1]:
		var p=U*1.68+Z*.131*side
		box(p,.89,1.39,.03,CLOTH[variant],LIME)
		box(p+U*.716,1.16,.056,.064,BOARD,OAK)
		p+=Z*.02*side
		for x in [-1,1]:
			box(p+X*.386*x,.032,1.35,.012,BRASS)
			for y in [-1,1]:
				beam(p+X*.274*x,p+U*.423*y,.041,LINEN,FLAT)
				box(p+U*.594*y,.78,.033,.016,BRASS)
		box(p,.086,.37,.019,BRASS)
		box(p,.222,.065,.022,BRASS)

func barrier(a,b,bottom,height):
	var p=frame*a+U*bottom
	var q=frame*b+U*bottom
	var rise=U*height
	for v in [p,q,q+rise,p,q+rise,p+rise]:faces.append(v)

func make_rooms(id,outline,floors):
	var plan=plans[id]
	var s=plan.stair
	var run=s[4]
	var axis=Transform3D(Basis(U,atan2(s[2],s[3])),Vector3(s[0],0,s[1]))
	stairs.append(axis)
	levels.append(floors)
	var variant=id%4
	frame=Transform3D.IDENTITY
	plane(outline,.103,Color("b28a65c7"),FLAG)
	plane(outline,STOREY*floors-.075,Color("bfa887"),LIME)
	for level in floors:
		var base=.103+level*STOREY
		if level>0:
			frame=Transform3D.IDENTITY
			for t in plan.deck:
				var a=vec(t[0])+U*base
				var b=vec(t[1])+U*base
				var c=vec(t[2])+U*base
				if (b-a).cross(c-a).y<0:
					var tmp=b
					b=c
					c=tmp
				quad(a,b,c,null,Color("976747"),OAK)
				for j in range(-3,0):
					var ft=axis.affine_inverse()*surfaces[OAK].pos[j]
					surfaces[OAK].uv[j]=Vector2(ft.x,ft.z)/1.86
				var down=U*.169
				quad(a-down,c-down,b-down,null,Color("d0b896"),LIME)
			frame=axis.translated(U*base)
			for side in [-1,1]:box(Vector3(.55*side,-.085,run/2),.09,.17,run,WOOD,OAK)
			for z in [0.,run]:box(Vector3(0,-.085,z),1.18,.17,.095,WOOD,OAK)
		frame=axis.translated(U*base)
		var shape=Transform3D(frame.basis.scaled_local(Vector3(1,1,run)),frame.origin)
		furnish("rail" if level==floors-1 else "flight",0,shape)
		frame=Transform3D.IDENTITY
		detail=true
		for line in plan.beams:
			beam(Vector3(line[0],base+2.935,line[1]),Vector3(line[2],base+2.935,line[3]),.169,WOOD)
		for it in plan.items[level]:
			frame=Transform3D(Basis(U,atan2(-it[4],it[3])),Vector3(it[1],base,it[2]))
			if it[0]=="partition":
				partition(it[5],variant)
				if it==plan.items[level][0]:
					box(X*(it[5]+1.91)*.5+U*2.686,2.01,.56,.163,Color("d1b38a"),LIME)
					box(X*(it[5]+1.91)*.5+U*2.34,2.08,.16,.228,WOOD,OAK)
			else:
				furnish(it[0],variant,frame)
				register_lights(id,level,it[0],frame)
			var a=X*it[5]*.5
			var b=Z*it[6]*.5
			for signum in [-1,1]:
				barrier((a-b)*signum,(a+b)*signum,0.,1.01)
				barrier((a+b)*signum,(-a+b)*signum,0.,1.01)
		detail=false
	frame=axis
	for side in [-1.,1.]:
		var edge=X*.56*side
		barrier(edge,edge+Z*run,0.,floors*STOREY)
	barrier(-X*.56+Z*run,X*.56+Z*run,0.,1.42)
	barrier(-X*.56,X*.56,(floors-1)*STOREY,1.36)
	frame=Transform3D.IDENTITY

func follow_stair():
	var point=v2(player.position)
	if room_id<0 or not Geometry2D.is_point_in_polygon(point,building_polys[room_id]):
		room_id=-1
		for i in entrances.size():
			if point.distance_squared_to(v2(entrances[i].origin))<4900 and Geometry2D.is_point_in_polygon(point,building_polys[i]):
				room_id=i
				break
	if room_id<0:
		player.position.y=.91
		return
	# Use the same rise as the visible treads, smoothing out individual risers.
	var p=stairs[room_id].affine_inverse()*player.position
	var run=plans[room_id].stair[4]
	var fraction=clampf(p.z/run,0.,1.) if absf(p.x)<.56 else 0.
	var current=(player.position.y-.91)/STOREY
	var level=clampf(roundf(current-fraction)+fraction,0.,levels[room_id]-1)
	player.position.y=.91+STOREY*level

func turn_door(id,opened):
	door_motion.erase(id)
	set_swing(id,1. if opened else 0.)
	if opened:leaves[id].set_meta("opened",true)
	else:leaves[id].remove_meta("opened")

func set_swing(id,t):
	var angle=t*t*(3.-2.*t)*PI*.5
	leaves[id].transform=entrances[id].translated_local(Vector3(-.655,.05,-.153)).rotated_local(U,angle)

func obstructed(id,t):
	if player.position.y>3.:return false
	var p=entrances[id].affine_inverse()*player.position
	var angle=t*t*(3.-2.*t)*PI*.5
	var pivot=Vector2(-.655,-.153)
	var edge=pivot+Vector2(cos(angle),-sin(angle))*1.31
	return v2(p).distance_to(Geometry2D.get_closest_point_to_segment(v2(p),pivot,edge))<.423

func advance_doors(dt):
	for id in door_motion.keys():
		var motion=door_motion[id]
		var t=move_toward(motion.x,motion.y,dt/.49)
		if obstructed(id,t):
			prompt="Step clear of the door"
			continue
		if t==motion.y:turn_door(id,t>0.)
		else:
			set_swing(id,t)
			door_motion[id]=Vector2(t,motion.y)

func interact():
	if near_id<0:return
	var id=near_id
	if door_motion.has(id):
		var motion=door_motion[id]
		door_motion[id]=Vector2(motion.x,1.-motion.y)
	else:
		var t=1. if leaves[id].has_meta("opened") else 0.
		door_motion[id]=Vector2(t,1.-t)

func casement(p,paint,shutter):
	# A recessed, glazed opening with moulding on both sides and divided lights.
	var q=p-Z*.096
	var shade=rng.randi_range(0,3)
	var trim=WOOD.lightened(shade*.026)
	for side in [-1,1]:
		box(q+X*side*.536,.095,1.55,.32,trim,OAK)
		box(q+U*.724*side,1.16,.107,.325,trim,OAK)
		box(q+U*.224*side,1.05,.041,.094,WOOD,OAK)
	box(q,.058,1.39,.114,WOOD,OAK)
	box(q-U*.811,1.41,.115,.567,PALE,ST)
	box(q+U*.825,1.34,.116,.39,WOOD,OAK)
	glass.put(frame*(q-X*.505-U*.68),frame*(q+X*.505-U*.68),frame*(q+X*.505+U*.68),frame*(q-X*.505+U*.68),Color.WHITE,1.)
	if shutter:
		for side in [-1,1]:
			var panel=p+X*.898*side+Z*.092
			furnish("shutterR" if side==1 else "shutterL",SHUTTERS.find(paint.to_html(false).to_lower()),frame.translated_local(panel))
	dress_window(p)

func glaze():
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(.49,.7,.76,.15)
	mat.roughness=.18
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var panes=MeshInstance3D.new()
	panes.mesh=ArrayMesh.new()
	glass.commit(panes.mesh,mat)
	panes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panes)
	print("Casements ",glass.pos.size()/4)

const WALL_OUTER=.025
const WALL_INNER=.215

# Both incident edges use the same offset-line intersection at a re-entrant
# corner. Convex corners already overlap. Keep that overlap on short returns
# where trimming to the intersection could invert the wall or clip a jamb.
func wall_joins(outline):
	# Weld survey slivers shorter than the facade setback. Keep original
	# segment indices for the entrance, windows, roof and collision data.
	var corners=[]
	var joins=[]
	joins.resize(outline.size())
	for i in outline.size():
		if outline[i].distance_to(outline[i-1])>=WALL_OUTER:corners.append(i)
	for j in corners.size():
		var i=corners[j]
		var next=corners[(j+1)%corners.size()]
		var p=outline[i]
		var before=p-outline[corners[j-1]]
		var after=outline[next]-p
		var n=before.normalized().cross(U)
		var m=after.normalized().cross(U)
		var bisector=(n+m)/maxf(1.+n.dot(m),.00001)
		var trim=bisector.dot(after.normalized())*WALL_INNER
		var limit=minf(.28,.45*minf(before.length(),after.length()))
		var join=null if trim>limit else [p,bisector]
		while i!=next:
			joins[i]=join
			i=(i+1)%outline.size()
	return joins

# The plaster and trim share a cut plane, each at its own depth.
func wall_section(a,b,h,height,outer,inner,base,mat,left,right):
	if left==null:left=[frame*(X*a),-frame.basis.z]
	if right==null:right=[frame*(X*b),-frame.basis.z]
	# Work in world space so even shallow angles share bit-identical vertices.
	var l=left[0]+left[1]*outer+U*h
	var r=right[0]+right[1]*outer+U*h
	var back_l=left[0]+left[1]*inner+U*h
	var back_r=right[0]+right[1]*inner+U*h
	var rise=U*height
	var saved=frame
	frame=Transform3D.IDENTITY
	quad(l,r,r+rise,l+rise,base,mat)
	quad(back_r,back_l,back_l+rise,back_r+rise,base,mat)
	quad(back_l,l,l+rise,back_l+rise,base,mat)
	quad(r,back_r,back_r+rise,r+rise,base,mat)
	quad(l+rise,r+rise,back_r+rise,back_l+rise,base,mat)
	quad(back_l,back_r,r,l,base,mat)
	frame=saved

func skin(a,b,h,height,base,mat,left=null,right=null):
	if b<=a:return null
	var edge=frame.basis.x
	var normal=frame.basis.z
	var first=surfaces[mat].pos.size() if surfaces.has(mat) else 0
	wall_section(a,b,h,height,WALL_OUTER,WALL_INNER,base,mat,left,right)
	var batch=surfaces[mat]
	var scale_m=3.2 if mat==LIME else (3.4 if mat==BRICK else 3.5)
	wall_finish(batch,first,4,edge,scale_m,is_equal_approx(height,.89))
	for j in range(first+4,first+8):
		var pt=batch.pos[j]
		batch.uv[j]=Vector2(pt.dot(edge),pt.y)/scale_m
	wall_finish(batch,first+8,8,normal,scale_m)

	if check_walls:
		# Read the actual vertical faces, independent of the collision shell.
		var strip=PackedVector2Array()
		for j in [0,1,4,5]:strip.append(v2(batch.pos[first+j]))
		assert((strip[1]-strip[0]).dot(v2(edge))>0. and (strip[2]-strip[3]).dot(v2(edge))>0., "Inverted wall or jamb")
		return strip
	return null

var check_walls="--storm-check" in OS.get_cmdline_user_args()
var checked_joins=0
var welded_joins=0
var overlapping_joins=0

func check_wall_ring(id,level,ends):
	for i in ends.size():
		var a=ends[i][1]
		var b=ends[i-1][0]
		if a[1]!=b[0] or a[2]!=b[3]:
			assert(not Geometry2D.intersect_polygons(a,b).is_empty(),"Open wall joint at home %d, level %d, vertex %d"%[id,level,i])
			overlapping_joins+=1
		checked_joins+=1

var roofs=JSON.parse_string(FileAccess.get_file_as_string("res://storm_roofs.json"))

func roof_point(p,h):
	return Vector3(p[0],p[2]+h,p[1])

func hip_roof(plan,h,tile):
	for face in plan.tris:
		var a=roof_point(face[0],h)
		var b=roof_point(face[1],h)
		var c=roof_point(face[2],h)
		var normal=(b-a).cross(c-a).normalized()
		if normal.y<0.:
			normal=-normal
			quad(a,c,b,null,tile,TILE)
		else:quad(a,b,c,null,tile,TILE)
		var across=normal.cross(U).normalized()
		var down=normal.cross(across)
		var batch=surfaces[TILE]
		for n in range(-3,0):
			var v=batch.pos[n]
			batch.uv[n]=Vector2(v.dot(across),v.dot(down))/3.3
	for line in plan.ridges:
		beam(roof_point(line[0],h),roof_point(line[1],h),.123,tile.darkened(.1),TILE)

func build_lot(id,outline,choice):
	var side=int(choice[0])
	var origin=outline[side].lerp(outline[(side+1)%outline.size()],choice[1])
	var direction=(outline[side]-outline[(side+1)%outline.size()]).normalized()
	var angle=atan2(direction.z*-1,direction.x)
	var floors=rng.randi_range(2,3)
	var h=floors*3.18
	var half=rng.randf()<.58
	var wall=tint(Color(pick(PLASTER)))
	var stone=tint(ROCK)
	var tile=Color(pick(ROOFS))
	# Separate finish selection from the random stream used for the room and window layout.
	finish_code=(id*31+int(absf(origin.x*7.+origin.z*13.)))%3
	stone*= [Color("f6e5cb"),Color("dbccb5"),Color("eee9df")][finish_code]
	var lower=BRICK if id%4==1 else ST
	if lower==BRICK:stone=tint([Color("b36443"),Color("965740"),Color("ae7155")][finish_code])
	var style=rng.randi_range(0,SHUTTERS.size()-1)
	var paint=Color(SHUTTERS[style])
	var hi=-INF
	var lo=INF
	for pt in outline:
		lo=minf(lo,pt.dot(direction))
		hi=maxf(hi,pt.dot(direction))
	var ridge=(lo+hi)/2
	var slope=clampf(8./(hi-lo),.29,.82)
	frame=Transform3D.IDENTITY
	make_rooms(id,outline,floors)
	var plan=roofs[id]
	var hip=plan.has("tris")
	if hip:hip_roof(plan,h,tile)
	else:
		var indices=Geometry2D.triangulate_polygon(polygon(outline))
		for j in range(0,indices.size(),3):
			var tri=[outline[indices[j]],outline[indices[j+1]],outline[indices[j+2]]]
			for signum in [-1,1]:
				var loop=[]
				var a=tri[-1]
				var prev=(a.dot(direction)-ridge)*signum
				for b in tri:
					var next=(b.dot(direction)-ridge)*signum
					if prev*next<0:loop.append(a.lerp(b,prev/(prev-next)))
					if next>=0:loop.append(b)
					a=b
					prev=next
				for k in loop.size():
					loop[k]+=U*(h+slope*((hi-lo)*.5-absf(loop[k].dot(direction)-ridge)))
				for k in range(2,loop.size()):
					var before=surfaces[TILE].pos.size() if surfaces.has(TILE) else 0
					quad(loop[0],loop[k],loop[k-1],null,tile,TILE)
					var batch=surfaces[TILE]
					for n in range(before,before+3):
						var pt=batch.pos[n]
						batch.uv[n]=Vector2(pt.dot(direction.cross(U)),absf(pt.dot(direction)-ridge)*sqrt(1+slope*slope))/3.3
	var joins=wall_joins(outline)
	var ends=[]
	if check_walls:
		for level in floors:ends.append([])
	for i in outline.size():
		var b=outline[i]
		var a=outline[(i+1)%outline.size()]
		var edge=(b-a).normalized()
		var width=a.distance_to(b)
		var axis=Basis(U,atan2(-edge.z,edge.x))
		var points=[a,b]
		var left=a.dot(direction)-ridge
		var right=b.dot(direction)-ridge
		if not hip and left*right<0:points.insert(1,a.lerp(b,left/(left-right)))
		frame=Transform3D.IDENTITY
		for j in range(1,points.size()):
			var l=points[j-1]
			var r=points[j]
			if hip:
				beam(l+U*h,r+U*h,.165,WOOD)
				continue
			var x=l+U*(h+slope*((hi-lo)*.5-absf(l.dot(direction)-ridge)))
			var y=r+U*(h+slope*((hi-lo)*.5-absf(r.dot(direction)-ridge)))
			var prev=surfaces[LIME].pos.size() if surfaces.has(LIME) else 0
			quad(l+U*(h-.06),r+U*(h-.06),y,x,wall,LIME)
			var batch=surfaces[LIME]
			wall_finish(batch,prev,4,edge,3.2)
			beam(x,y,.146,WOOD)
		frame=Transform3D(axis,a)
		var center=width*(1.-choice[1]) if side==i else -100.
		var count=maxi(1,roundi(width/3.15))
		var size=width/count
		var clear=(settlement.fronts[id][i] or i==side) and width>1.7
		if i==side:
			block(Vector3.ZERO,X*(center-.72))
			block(X*(center+.72),X*width)
			frame=Transform3D(axis,origin)
			entrance(id,style)
			frame=Transform3D(axis,a)
		else:block(Vector3.ZERO,X*width)
		barrier(Vector3.ZERO,X*width,2.87,h-2.87)
		if clear:
			dress_wall(id,i,width,center,size)
			if i==side and width>5.1 and slope*(hi-lo)*.5>2.45:
				if not hip and slope*((hi-lo)*.5-absf(a.dot(direction)+width*.5-ridge)-.71)>1.91:
					window(Vector3(width*.5,h+1.,0),paint,false)
				else:rng.randi_range(0,3) # Preserve subsequent facade choices.
			if i==side and center>=2.45 and id%3==1:
				garden(Vector3(center-1.39,.092,.46))
			for level in range(1,floors+1):
				box(X*width*.5+U*(STOREY*level-.084),width,.166,.185,WOOD if half else stone,OAK if half else ST)
		for j in count:
			var u=(j+.5)*size
			if half and clear:
				box(X*(j*size+.08)+U*((h+STOREY)/2),.155,h-STOREY,.185,WOOD,OAK)
				if j==count-1:box(X*(width-.08)+U*((h+STOREY)/2),.155,h-STOREY,.185,WOOD,OAK)
			if clear:
				# The casement closes a real opening. It must live as long as the facade,
				# independent of distance culling for furniture and shutter instances.
				for level in floors:
					if level==0 and absf(u-center)<1.8:continue
					casement(X*u+U*(level*STOREY+1.63),paint,size>2.65 and (level+id)%3!=0)
		if width<WALL_OUTER:
			if check_walls:welded_joins+=floors
			continue
		for level in floors:
			var y=level*STOREY
			var base=stone if level==0 else wall
			var mat=lower if level==0 else LIME
			var openings=[]
			if level==0 and i==side:openings.append([center-.72,center+.72,0.,2.35])
			if clear:
				for j in count:
					var u=(j+.5)*size
					if level==0 and absf(u-center)<1.8:continue
					openings.append([u-.56,u+.56,.89,2.37])
			openings.sort_custom(func(l,r):return l[0]<r[0])
			var cursor=0.
			var start_join=joins[(i+1)%outline.size()]
			var first_strip=null
			for opening in openings:
				var strip=skin(cursor,opening[0],y,STOREY,base,mat,start_join)
				if cursor==0.:first_strip=strip
				start_join=null
				if opening[2]>0:skin(opening[0],opening[1],y,opening[2],base,mat)
				skin(opening[0],opening[1],y+opening[3],STOREY-opening[3],base,mat)
				cursor=opening[1]
			var last_strip=skin(cursor,width,y,STOREY,base,mat,start_join,joins[i])
			if check_walls:ends[level].append([last_strip if openings.is_empty() else first_strip,last_strip])
			if width>2.6:
				detail=true
				var end_a=joins[(i+1)%outline.size()]
				if level>0 or i!=side:
					wall_section(0.,width,y+.109,.204,.185,.295,WOOD,OAK,end_a,joins[i])
				wall_section(0.,width,y+2.902,.166,.155,.325,WOOD,OAK,end_a,joins[i])
				detail=false
	frame=Transform3D.IDENTITY
	if check_walls:
		for level in floors:check_wall_ring(id,level,ends[level])
	var chimney=vec(plan.stack)
	var top=h+plan.height
	box(chimney+U*((h+top+1.4)/2),.68,top-h+1.58,.72,stone,ST)
	box(chimney+U*(top+1.45),.83,.25,.86,PALE,ST)
	homes+=1
