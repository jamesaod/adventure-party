extends "res://storm_joinery.gd"
## Stormbloom-specific materials and street details. Keep Bellwick and the water ripple intact.
var water_ripple
var finish_code=0
var wear_rng=RandomNumberGenerator.new()

func textures():
	super.textures()
	water_ripple=materials[LIME].get_shader_parameter("relief")
	var maps=[]
	var file=FileAccess.open("res://storm_surfaces.bin",FileAccess.READ)
	const STRIDE=512*512*4
	if not file or file.get_length()!=12*STRIDE:
		push_error("Rebuild the Stormbloom surface maps with node scripts/storm-materials.mjs")
		return
	for i in 12:
		var img=Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,file.get_buffer(STRIDE))
		img.generate_mipmaps()
		maps.append(ImageTexture.create_from_image(img))
	file.close()
	var finishes={ST:[0,1,2],BRICK:[3,4,4],LIME:[5,6,4],TILE:[7],OAK:[8],ROAD:[9],FLAG:[10]}
	for id in finishes:
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://storm_surface.gdshader")
		var ids=finishes[id]
		mat.set_shader_parameter("kind",id)
		mat.set_shader_parameter("relief",maps[ids[0]])
		mat.set_shader_parameter("second_map",maps[ids[1%ids.size()]])
		mat.set_shader_parameter("third_map",maps[ids[2%ids.size()]])
		mat.set_shader_parameter("weather",maps[11])
		materials[id]=mat

# Preserve the same texture origin on both sides of an opening and across floors.
func wall_finish(batch,first,count,along,scale_m,below_sill=false):
	for j in range(first,first+count):
		var wp=batch.pos[j]
		batch.uv[j]=Vector2(wp.dot(along),wp.y)/scale_m
		var c=batch.color[j]
		c.a=(finish_code+(3 if below_sill else 0))/8.
		batch.color[j]=c

# Build reusable street pieces once, then instance them in the same neighbourhood
# batches as the interiors. Their random stream never affects the house plans.
func fittings():
	super.fittings()
	var saved=frame
	frame=Transform3D.IDENTITY
	lantern()
	cache_piece("lamp0")
	for i in 4:
		wear_rng.seed=4109+i*888
		creeper(i)
		cache_piece("creeper"+str(i))
		sill_herbs(i)
		cache_piece("herbs"+str(i))
		linen(i)
		cache_piece("linen"+str(i))
		sweepings()
		cache_piece("drift"+str(i))
		shutter_leaf(Color(SHUTTERS[i]),1)
		cache_piece("shutterR"+str(i))
		shutter_leaf(Color(SHUTTERS[i]),-1)
		cache_piece("shutterL"+str(i))
	for i in range(4,SHUTTERS.size()):
		shutter_leaf(Color(SHUTTERS[i]),1)
		cache_piece("shutterR"+str(i))
		shutter_leaf(Color(SHUTTERS[i]),-1)
		cache_piece("shutterL"+str(i))
	frame=saved

func cache_piece(key):
	var mesh=ArrayMesh.new()
	for id in surfaces:surfaces[id].commit(mesh,materials[id])
	fixtures[key]=mesh
	surfaces.clear()

func lantern():
	var p=Vector3(0,2.64,.42)
	box(Vector3(0,2.87,.016),.108,.302,.069,IRON)
	box(Vector3(0,3.,.25),.039,.041,.55,IRON)
	beam(Vector3(0,2.75,0),Vector3(0,3.,.297),.03,IRON,FLAT)
	box(p+U*.317,.028,.129,.028,IRON)
	lathe(p,.125,.161,.225,6,Color("ffce82"),FLAT)
	for i in 6:
		var dir=radial(i*TAU/6.)
		beam(p+dir*.126,p+U*.225+dir*.164,.019,IRON,FLAT)
	lathe(p-U*.028,.142,.142,.03,6,IRON,FLAT)
	lathe(p+U*.224,.198,.046,.102,6,IRON,FLAT)
	lathe(p+U*.224,.199,.199,.011,6,BRASS,FLAT)
	lathe(p-U*.083,.035,.123,.055,6,IRON,FLAT)

func shutter_leaf(paint,side):
	for i in 5:
		box(X*(i-2)*.102,.099,1.47,.076,paint.lightened(.028*(i%3)),OAK)
	for y in [-.53,.53]:
		box(U*y+Z*.055,.51,.071,.039,paint.darkened(.25))
		for x in [-.19,.19]:box(X*x+U*y+Z*.078,.024,.024,.017,IRON)
		box(-X*.244*side+U*y+Z*.049,.066,.116,.081,IRON)
	beam(-X*.20*side-U*.49+Z*.056,X*.20*side+U*.49+Z*.056,.051,paint.darkened(.12))

func sprig(p,dir,across,c):
	var joint=p+dir*.45
	var vein=joint+Z*.015
	for side in [-1.,1.]:
		var tip=joint+across*side
		quad(p,tip,vein,null,c)
		quad(vein,tip,p+dir,null,c.lightened(.041))

func creeper(style):
	var length_m=[2.4,3.7,4.6,5.7][style]
	var green=[Color("485825"),Color("516332"),Color("69542b"),Color("394e21")][style]
	for strand in 5:
		var start=Vector3(.0,.09,.041)
		var reach=length_m*wear_rng.randf_range(.47,1.02)
		for j in ceili(reach/.235):
			var y=(j+1)*.235
			var x=.066*(strand-2)+sin(y*3.1+strand)*.065+sin(y*1.42)*.067
			var tip=Vector3(x,y,.061+.041*sin(y*2.7+strand))
			beam(start,tip,.018,WALNUT,FLAT)
			for k in 6:
				var p=start.lerp(tip,wear_rng.randf())+Z*wear_rng.randf_range(.0,.065)
				var angle=wear_rng.randf_range(-1.71,1.71)
				var r=wear_rng.randf_range(.092,.218)
				var dir=Vector3(sin(angle),-cos(angle),.43)*r
				sprig(p,dir,Vector3(cos(angle),sin(angle),.04)*r*.49,green*wear_rng.randf_range(.68,1.43))
			start=tip

func bloom(p,r,c):
	for j in 6:
		var axis=radial(j*TAU/6.)
		var side=axis.cross(U)*r*.39
		var mid=p+(axis*.72+U*.09)*r
		quad(p,mid-side,p+(axis+U*.65)*r,mid+side,c)
	quad(p-X*r*.31,p-Z*r*.31,p+X*r*.31,p+Z*r*.31,OCHRE)

func sill_herbs(style):
	var clay=[Color("a95032"),Color("7e5435"),Color("b36a4c"),Color("5f6962")][style]
	lathe(Vector3.ZERO,.078,.113,.185,10,clay,LIME)
	lathe(U*.165,.123,.123,.037,10,clay.darkened(.12),FLAT)
	lathe(U*.2,.107,.107,.008,10,DARK,FLAT)
	for j in 9:
		var dir=radial(j*2.4)
		var root=U*.205
		var tip=root+U*wear_rng.randf_range(.11,.31)+dir*wear_rng.randf_range(.038,.17)
		beam(root,tip,.009,Color("4b5522"),FLAT)
		for k in 5:
			var along=radial(k*2.4+j)
			sprig(root.lerp(tip,.25+k*.134),(along+U*.55)*.108,along.cross(U)*.036,Color("637431")*wear_rng.randf_range(.71,1.31))
		if j%2==0 and style!=1:bloom(tip,.049,[Color("d83b24"),LINEN,Color("fad16e"),Color("aa4884")][style])

# Folded drying cloth, with two woven stripes, tucked across the stone sill.
func linen(style):
	var fabric=[LINEN,Color("8c4737"),Color("587079"),Color("c8985e")][style]
	var border=CLOTH[(style+1)%4]
	var len=.56+style*.09
	var steps=[0.,.69,.735,.79,.815,1.]
	for j in 14:
		var a=(j-7)*.049
		var b=a+.049
		var left=Vector3(a,0,.213+.017*sin(j*1.43))
		var right=Vector3(b,0,.213+.017*sin((j+1)*1.43))
		quad(X*a,left,right,X*b,fabric,LIME)
		var drop_a=Vector3(.014,-len+.017*sin(j*.94),.041)
		var drop_b=Vector3(.014,-len+.017*sin((j+1)*.94),.041)
		for i in range(1,steps.size()):
			quad(left+drop_a*steps[i-1],left+drop_a*steps[i],right+drop_b*steps[i],right+drop_b*steps[i-1],border if i in [2,4] else fabric,LIME)

func sweepings():
	for i in 43:
		var p=Vector3(wear_rng.randf_range(-.48,.48),.108+wear_rng.randf()*.004,.032+pow(wear_rng.randf(),2)*.38)
		var dir=radial(wear_rng.randf()*TAU)
		var r=wear_rng.randf_range(.029,.086)
		var side=dir.cross(U)*r*.46
		quad(p-dir*r,p+side+U*.006,p+dir*r,p-side,[Color("8c612f"),Color("584029"),Color("9c8040")][i%3])
	for i in 14:
		var root=Vector3(wear_rng.randf_range(-.23,.23),.099,.014+wear_rng.randf()*.052)
		var tip=root+Vector3(wear_rng.randf_range(-.083,.083),wear_rng.randf_range(.046,.18),wear_rng.randf()*.11)
		quad(root-X*.013,root+X*.013,tip,null,Color("68642c")*wear_rng.randf_range(.66,1.21))

func dress_wall(id,side,width,door,bay_size):
	wear_rng.seed=45674+id*475+side*77
	if bay_size>2.62 and width>bay_size+.05:
		var anchor=bay_size*floorf(width/bay_size*.5)
		line_posts.append([frame*Vector3(anchor,5.3,.0),frame.basis.z,id])
	var x=width-.52 if wear_rng.randf()<.5 else .52
	if absf(x-door)<2.:x=width-x
	if absf(x-door)<2.:return
	if bay_size>2.36 and wear_rng.randf()<.55:
		furnish("creeper",wear_rng.randi_range(0,3),frame.translated_local(X*(width-.292 if x>width*.5 else .292)))
	if wear_rng.randf()<.94:
		furnish("drift",wear_rng.randi_range(0,3),frame.translated_local(X*x))

func dress_window(p):
	var roll=wear_rng.randf()
	var style=wear_rng.randi_range(0,3)
	if p.y>3. and roll<.089:
		furnish("linen",style,frame.translated_local(p+Vector3(0,-.746,0)))
	elif roll<.245:
		furnish("herbs",style,frame.translated_local(p+Vector3(-.23,-.752,.069)))
		if wear_rng.randf()<.56:furnish("herbs",(style+1)%4,frame.translated_local(p+Vector3(.23,-.752,.069)))

# Retain the garden's original RNG consumption so later houses stay unchanged.
func garden(p):
	lathe(p,.22,.36,.55,10,Color("ab5738"),LIME)
	lathe(p+U*.48,.39,.39,.085,10,Color("a35738"))
	shrub(p+U*.85,.53,Color("69783b"))
	for i in 9:
		var tip=p+radial(i*2.4)*randf2(.21,.43)+U*randf2(.85,1.3)
		var col=pick([Color("da4936"),Color("f3b574")])
		beam(p+U*.54,tip,.014,Color("4b5328"),FLAT)
		bloom(tip,.077,col)

# Only span a lane between facing upper-storey posts, never over the square
# or through a third house. A 5.30 m anchor leaves >3.5 m under the wash.
var line_posts=[]
var line_views=[]

func line_point(a,b,t):
	return a.lerp(b,t)-U*2.36*t*(1.-t)

func hang_wash(a,b):
	for pt in [a,b]:box(pt,.161,.165,.159,IRON)
	var across=(b-a).normalized()
	var out=across.cross(U)
	var span_m=a.distance_to(b)
	for j in 18:
		beam(line_point(a,b,j/18.),line_point(a,b,(j+1)/18.),.018,WOOD,FLAT)
	var start=wear_rng.randf_range(.68,1.14)
	while start<span_m-1.1:
		var w=wear_rng.randf_range(.39,.96)
		if start+w>span_m-.53:break
		var h=wear_rng.randf_range(.5,1.02)
		var cloth=[LINEN,Color("d7bfa2"),Color("c3b49b"),Color("798b8a"),Color("955747")][wear_rng.randi_range(0,4)]
		var sweep=out*wear_rng.randf_range(-.12,.17)-U*h
		for j in 10:
			var p=line_point(a,b,(start+w*j*.1)/span_m)
			var q=line_point(a,b,(start+w*(j+1)*.1)/span_m)
			var v=sweep+out*.048*sin(j*1.72)+U*.022*sin(j*1.4)
			var u=sweep+out*.048*sin((j+1)*1.72)+U*.022*sin((j+1)*1.4)
			quad(p,q,q+u,p+v,cloth,LIME)
			if j==0 or j==9:box((p+q)*.5,.03,.084,.036,BOARD)
		start+=w+wear_rng.randf_range(.12,.43)

func dress_lanes(polys,fortifications,trees):
	wear_rng.seed=11754
	var bins={}
	for post in line_posts:
		var cell=Vector2i((Vector2(post[0].x,post[0].z)/10.).floor())
		if not bins.has(cell):bins[cell]=[]
		bins[cell].append(post)
	var bounds=[]
	for poly in polys:
		var rect=Rect2(poly[0],Vector2.ZERO)
		for v in poly:rect=rect.expand(v)
		bounds.append(rect)
	frame=Transform3D.IDENTITY
	for post in line_posts:
		if wear_rng.randf()>.27:continue
		var a=post[0]
		var cell=Vector2i((Vector2(a.x,a.z)/10.).floor())
		var best=null
		var length_m=9.2
		for i in range(-1,2):
			for j in range(-1,2):
				for other in bins.get(cell+Vector2i(i,j),[]):
					if other[2]==post[2]:continue
					var v=other[0]-a
					var dist=v.length()
					if dist<3.8 or dist>=length_m:continue
					if post[1].dot(v)<.88*dist or other[1].dot(v)>-.88*dist:continue
					best=other
					length_m=dist
		if best==null:continue
		var b=best[0]
		var center=(a+b)*.5
		if line_views.any(func(pt):return pt.distance_to(center)<19.):continue
		var x=Vector2(a.x,a.z)
		var y=Vector2(b.x,b.z)
		var blocked=false
		var box2=Rect2(x,Vector2.ZERO).expand(y).grow(.3)
		for k in polys.size():
			if k==post[2] or k==best[2] or not box2.intersects(bounds[k]):continue
			var poly=polys[k]
			for j in poly.size():
				var gap=Geometry2D.get_closest_points_between_segments(x,y,poly[j-1],poly[j])
				if gap[0].distance_to(gap[1])<.29:
					blocked=true
					break
			if blocked:break
		if blocked:continue
		for wall in fortifications:
			var gap=Geometry2D.get_closest_points_between_segments(x,y,Vector2(wall[0][0],wall[0][1]),Vector2(wall[1][0],wall[1][1]))
			if gap[0].distance_to(gap[1])<1.4:blocked=true
		for t in trees:
			var pt=Vector2(t[0],t[1])
			if pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,x,y))<3.9:blocked=true
		if blocked:continue
		line_views.append(center)
		hang_wash(a,b)
	print("Wash lines ",line_views.size())
	line_posts.clear()
	flush()

