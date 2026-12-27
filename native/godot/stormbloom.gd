extends Node3D
# Watabou MFCG 0.12.3, size 8, seed 47231. Exported map only.
signal finished
const SCALE := 0.5
var cam := Camera3D.new()
var walker := CharacterBody3D.new()
var mesh_builder := SurfaceTool.new()
var overhead := false
var dragging := 0
var span := 570.0
var center := Vector2(-75,-22)
var yaw := 1.27
var angled := false
var pitch := 0.26
var label := Label.new()
var solid := PackedVector3Array()
var count := 0
var gates := {}

func ring(raw) -> PackedVector2Array:
	var p := PackedVector2Array()
	for v in raw:
		p.append(Vector2(v[0],-v[1])*SCALE)
	if p.size()>1 and p[0]==p[-1]: p.resize(p.size()-1)
	return p

func xyz(v:Vector2,h:float)->Vector3:
	return Vector3(v.x,h,v.y)

func triangle(a:Vector3,b:Vector3,c:Vector3,col:Color,block:=false):
	var normal := (b-a).cross(c-a).normalized()
	mesh_builder.set_color(col)
	mesh_builder.set_normal(normal)
	for v in [a,c,b]:
		mesh_builder.add_vertex(v)
		if block: solid.append(v)

func slab(p:PackedVector2Array,h:float,col:Color):
	var indices := Geometry2D.triangulate_polygon(p)
	var key := 0
	if col==Color("849058"): key=5
	if col==Color("c6ad88"): key=4
	if col==Color("d5bd98"): key=3
	if maps.has(key):
		if not ground_batches.has(key):
			ground_batches[key]=SurfaceTool.new()
			ground_batches[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		var batch:SurfaceTool=ground_batches[key]
		for idx in indices:
			batch.set_normal(Vector3.UP)
			batch.set_color(Color.WHITE)
			batch.set_uv(p[idx]/(6.0 if key==5 else 12.0))
			batch.add_vertex(xyz(p[idx],h))
		return
	if indices.is_empty(): push_error("Invalid town polygon")
	for i in range(0,indices.size(),3):
		triangle(xyz(p[indices[i]],h),xyz(p[indices[i+2]],h),xyz(p[indices[i+1]],h),col)

func face(a:Vector2,b:Vector2,h:float,col:Color):
	triangle(xyz(a,0),xyz(b,0),xyz(b,h),col,true)
	triangle(xyz(a,0),xyz(b,h),xyz(a,h),col,true)

func mass(p:PackedVector2Array,h:float,col:Color,top:Color):
	slab(p,h,top)
	for i in p.size(): face(p[i-1],p[i],h,col)

func strip(a:Vector2,b:Vector2,width:float,h:float,col:Color,block:=false):
	var n := (b-a).normalized().orthogonal()*width*0.5
	var p := PackedVector2Array([a+n,b+n,b-n,a-n])
	if block: mass(p,h,col,col.lightened(0.15))
	else: slab(p,h,col)

var maps := {}
var ground_batches := {}
func make_mat(tex:Texture2D=null):
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture=tex
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT
	mat.roughness=1
	return mat

func market() -> Array:
	var runtime = JSON.parse_string(FileAccess.get_file_as_string("res://workshop_runtime.json"))
	var output := []
	var path := ProjectSettings.globalize_path("user://storm-market-%s.bin" % OS.get_process_id())
	if OS.execute(runtime.node,[runtime.repo.path_join("scripts/stormbloom-market.mjs"),path],output,true)!=0:
		push_warning(str(output))
		return []
	var ids = JSON.parse_string(output[0])
	var bytes := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	const SIZE := 512*512*4
	if not ids is Array or bytes.size()<=4*SIZE or (bytes.size()-4*SIZE)%108: return []
	for i in 4:
		var img := Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,bytes.slice(i*SIZE,(i+1)*SIZE))
		img.generate_mipmaps()
		maps[i+1]=ImageTexture.create_from_image(img)
	var grass := Image.load_from_file(runtime.repo.path_join("assets/textures/exploration/grass-short-v1.png"))
	if grass:
		grass.generate_mipmaps()
		maps[5]=ImageTexture.create_from_image(grass)
	var data := bytes.slice(4*SIZE).to_float32_array()
	var groups := [SurfaceTool.new(),SurfaceTool.new(),SurfaceTool.new()]
	for group in groups: group.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,data.size(),27):
		var st:SurfaceTool=groups[int(data[i+8])]
		var a := Vector3(data[i],data[i+1],data[i+2])
		var b := Vector3(data[i+9],data[i+10],data[i+11])
		var c := Vector3(data[i+18],data[i+19],data[i+20])
		st.set_normal((b-a).cross(c-a).normalized())
		for j in [i,i+18,i+9]:
			st.set_uv(Vector2(data[j+6],1-data[j+7]))
			st.set_color(Color(data[j+3],data[j+4],data[j+5]).linear_to_srgb())
			st.add_vertex(Vector3(data[j],data[j+1],data[j+2]))
	for i in 3:
		var houses := MeshInstance3D.new()
		houses.mesh=groups[i].commit()
		houses.material_override=make_mat(maps.get(i))
		add_child(houses)
	print("Market houses ",ids," triangles ",data.size()/27)
	return ids.map(func(id): return int(id))

func _ready():
	var layers := {}
	for f in JSON.parse_string(FileAccess.get_file_as_string("res://stormbloom.json")).features:
		layers[f.id]=f
	var detailed := market()
	if detailed.size()!=7: push_error("Market import incomplete")
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	slab(PackedVector2Array([Vector2(-2400,-2400),Vector2(2400,-2400),Vector2(2400,2400),Vector2(-2400,2400)]),-0.1,Color("849058"))
	slab(ring(layers.earth.coordinates[0]),0,Color("849058"))
	var shore := PackedVector2Array()
	for shape in layers.water.coordinates:
		shore=ring(shape[0])
		slab(shore,0.025,Color("397f91"))
		for i in shore.size():
			var a := shore[i-1]
			var b := shore[i]
			# Invisible collision plane along the shoreline.
			solid.append_array([xyz(a,0),xyz(b,0),xyz(b,3),xyz(a,0),xyz(b,3),xyz(a,3)])
	var road_points := PackedVector2Array()
	for key in ["roads","planks"]:
		for line in layers[key].geometries:
			var path := ring(line.coordinates)
			if key=="roads": road_points.append_array(path)
			for i in range(1,path.size()):
				var d := (path[i]-path[i-1]).normalized()*0.4
				strip(path[i-1]-d,path[i]+d,line.width*SCALE,0.05,Color("c6ad88") if key=="roads" else Color("98653d"))
	for shape in layers.squares.coordinates:
		slab(ring(shape[0]),0.07,Color("d5bd98"))
	for wall in layers.walls.geometries:
		var p := ring(wall.coordinates[0])
		for i in p.size():
			var a := p[i-1]
			var b := p[i]
			if shore.has(a) and shore.has(b): continue
			var d := (b-a).normalized()
			if road_points.has(a):
				gates[a]=true
				a+=d*3.6
			if road_points.has(b): b-=d*3.6
			strip(a,b,wall.width*SCALE,8,Color("77716b"),true)
	for key in ground_batches:
		var ground := MeshInstance3D.new()
		ground.mesh=ground_batches[key].commit()
		ground.material_override=make_mat(maps[key])
		add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed=47231
	for shape in layers.buildings.coordinates:
		var p := ring(shape[0])
		var roof:Color = [Color("9c4933"),Color("b86543"),Color("655963"),Color("596674")][rng.randi_range(0,3)]
		var h := 3.2*rng.randi_range(1,3)
		var tint := Color("e0c29b").darkened(rng.randf_range(0,0.21))
		if count in detailed:
			for i in p.size():
				var a := p[i-1]
				var b := p[i]
				solid.append_array([xyz(a,0),xyz(b,0),xyz(b,3),xyz(a,0),xyz(b,3),xyz(a,3)])
		else: mass(p,h,tint,roof)
		count+=1
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var view := MeshInstance3D.new()
	view.mesh=mesh_builder.commit()
	view.material_override=mat
	add_child(view)
	var boundary := ConcavePolygonShape3D.new()
	boundary.backface_collision=true
	boundary.set_faces(solid)
	var body := StaticBody3D.new()
	add_child(body)
	collider(body,boundary)
	var capsule := CapsuleShape3D.new()
	capsule.radius=0.34
	capsule.height=1.8
	add_child(walker)
	collider(walker,capsule)
	walker.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	walker.position=Vector3(-4,0.91,7)
	var sun := DirectionalLight3D.new()
	sun.basis=Basis.looking_at(-Vector3(.85,1,.55).normalized(),Vector3.UP)
	sun.light_color=Color("fff1df")
	sun.light_energy=2.65/PI
	sun.shadow_normal_bias=0.035
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=130
	add_child(sun)
	cam.environment=Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color=Color("759dd0")
	sky_mat.sky_horizon_color=Color("d9e8ff")
	sky_mat.ground_horizon_color=Color("d9e8ff")
	sky_mat.ground_bottom_color=Color("69635a")
	sky.sky_material=sky_mat
	cam.environment.sky=sky
	cam.environment.background_mode=Environment.BG_SKY
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	cam.environment.ambient_light_energy=1.2/PI
	cam.far=3000
	add_child(cam)
	cam.make_current()
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(label)
	label.position=Vector2(18,16)
	label.add_theme_constant_override("outline_size",6)
	print("Stormbloom buildings=",count," gates=",gates.size()," triangles=",view.mesh.get_faces().size()/3)
	if "--storm-check" in OS.get_cmdline_user_args(): check()

func collider(body,shape):
	var hit := CollisionShape3D.new()
	hit.shape=shape
	body.add_child(hit)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: dragging=0

func _input(e):
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		dragging=e.button_index if e.pressed else 0
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE: finished.emit()
		if e.keycode==KEY_V: angled=!angled
		if e.keycode==KEY_TAB:
			overhead=!overhead
			center=Vector2(walker.position.x,walker.position.z)
	if e is InputEventMouseButton and e.pressed and overhead:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: span=maxf(25,span*0.83)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: span=minf(1100,span/0.83)
	if e is InputEventMouseMotion and dragging!=0:
		if overhead: center-=e.relative*span/get_viewport().get_visible_rect().size.y
		else:
			yaw-=e.relative.x*0.005
			pitch=clampf(pitch-e.relative.y*0.005,-1.3,1.3)

func _physics_process(dt):
	var move := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).normalized()
	if overhead:
		center+=move*dt*span*0.55
		cam.set_orthogonal(span,0.1,3000)
		cam.rotation=Vector3(-0.72 if angled else -PI/2,0,0)
		cam.position=xyz(center,0)+cam.basis.z*clampf(span*1.2,90,1100)
	else:
		walker.velocity=xyz(move,0).rotated(Vector3.UP,yaw)*(9 if Input.is_key_pressed(KEY_SHIFT) else 4)
		walker.move_and_slide()
		cam.set_perspective(80,0.06,3000)
		cam.position=walker.position+Vector3.UP*0.74
		cam.rotation=Vector3(pitch,yaw,0)
	label.text="STORMBLOOM   /   %d buildings     •     Tab  %s     •     WASD     •     %s     •     Esc  Return" % [count,"Street" if overhead else "Map","Drag   /   Wheel   /   V tilt" if overhead else "L/R drag to look   /   Shift to run"]

func check():
	for i in 4: await get_tree().physics_frame
	for key in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var press := InputEventMouseButton.new()
		press.button_index=key
		press.pressed=true
		var motion := InputEventMouseMotion.new()
		motion.relative=Vector2(40,20)
		var initial := cam.rotation
		get_viewport().push_input(press)
		get_viewport().push_input(motion)
		await get_tree().physics_frame
		var after := cam.rotation
		press.pressed=false
		get_viewport().push_input(press)
		get_viewport().push_input(motion)
		await get_tree().physics_frame
		print("Drag ",key," changed=",not after.is_equal_approx(initial)," released=",cam.rotation.is_equal_approx(after))
		yaw=initial.y
		pitch=initial.x
		await get_tree().physics_frame
	label.hide()
	for mode in ["street","north","south","district"]:
		overhead=mode=="district"
		if mode=="north":
			yaw=0.45
			walker.position=Vector3(6,0.91,-5)
		if mode=="south":
			yaw=2.64
			walker.position=Vector3(5,0.91,-12)
			pitch=0.15
		if mode=="district":
			angled=true
			center=Vector2(-12,-6)
			span=65
		for i in 6: await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image()
		pic.save_png(OS.get_environment("AP_CAPTURE")+"/market-"+mode+".png")
	var tested := 0
	var hits := 0
	for f in JSON.parse_string(FileAccess.get_file_as_string("res://stormbloom.json")).features:
		if f.id!="roads": continue
		for line in f.geometries:
			var p := ring(line.coordinates)
			for i in range(1,p.size()):
				tested+=1
				if walker.test_move(Transform3D(Basis(),xyz(p[i-1],0.91)),xyz(p[i]-p[i-1],0)):
					hits+=1
					print("Blocked ",p[i-1]," to ",p[i])
	print("Roads tested=",tested," blocked=",hits," shore hit=",walker.test_move(Transform3D(Basis(),Vector3(0,0.91,0)),Vector3.RIGHT*40))
	get_tree().quit()

