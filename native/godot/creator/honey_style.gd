extends RefCounted

# The source study has a 1.90-unit neck-to-crown height and the eyes 0.24 units up.
# Creator face meshes are in mm relative to the eyes. Hair uses socket metres.
const SCALE=151.0
const OFFSET=Vector3(0,-35,-6)
var skin:ShaderMaterial
const LIV_OFFSET=Vector3(0,-41,-6)
var cuts={}

func fit_face(c, item):
	var liv=c.current==10
	var offset=LIV_OFFSET if liv else OFFSET
	var src=item.mesh
	var a=src.surface_get_arrays(0)
	var pts=a[Mesh.ARRAY_VERTEX]
	for i in pts.size():
		var p=pts[i]*SCALE+offset
		# Extend the lower neck under the torso rim without stretching the chin.
		var base=smoothstep(119.,158.,-p.y)
		p.y-=28.*base
		pts[i]=p
	a[Mesh.ARRAY_VERTEX]=pts
	var surface=src.surface_get_material(0)
	c.finish_skin(surface)
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,surface)
	item.mesh=mesh
	c.fitted_head=item
	c.fit_neck(item,0,true)
	skin=ShaderMaterial.new()
	if c.current==12:
		skin.shader=preload("res://creator/erin_skin.gdshader")
	elif c.current==14:
		skin.shader=preload("res://creator/meshy_guard_skin.gdshader")
	else:
		skin.shader=preload("res://creator/honey_skin.gdshader")
	skin.set_shader_parameter("complexion",surface.albedo_texture)
	skin.set_shader_parameter("grain",c.skin_grain)
	skin.set_shader_parameter("relief",surface.normal_texture)
	if c.current==16:skin.set_shader_parameter("crown",true)
	if c.current in [8,10]:
		skin.set_shader_parameter("liv",liv)
	item.set_surface_override_material(0,skin)

func colors(c):
	if skin:
		skin.set_shader_parameter("skin_color",c.dyes.Skin[1].color)
		skin.set_shader_parameter("eyes",c.dyes.Eyes[1].color)
		skin.set_shader_parameter("lip_color",c.lip_tint())

func fit_hair(c):
	var male=c.body_select.selected==1
	var austria=male and c.cut==14
	var liv=c.cut==19
	var cut_mesh=cuts.get(c.cut)
	if not cut_mesh:
		var style=preload("res://creator/austria_style.gd")
		var offset=style.OFFSET if male else (LIV_OFFSET if liv else OFFSET)
		var scale_mm=style.SCALE if male else SCALE
		var file={14:"AustriaHair.bin",18:"HoneyHair.bin",19:"LivWaves.bin",20:"ErinHair.bin",21:"GuardBob.bin",15:"ChiseledHair.bin",22:"BraidedCrown.bin"}[c.cut]
		cut_mesh=load_cut(file,scale_mm,offset)
		var mat=cut_mesh.surface_get_material(0)
		mat.set_shader_parameter("rigid_cut",male or c.cut==22)
		mat.set_shader_parameter("waves",liv)
		mat.set_shader_parameter("faceted_study",male or c.cut in [20,21,22])
		mat.set_shader_parameter("austria",austria)
		if c.cut==20:
			mat.set_shader_parameter("erin",true)
			mat.set_shader_parameter("body_surface",body_surface(c.parts.BaseTorso.mesh.surface_get_arrays(0)[0]))
		cuts[c.cut]=cut_mesh
	if male or c.cut==22:c.reset_lock_motion()
	else:c.setup_lock_motion(cut_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],0)
	cut_mesh.surface_get_material(0).set_shader_parameter("tucked",c.locks.get_meta("under_hat",false))
	c.locks.mesh=cut_mesh
	c.hair_colors.append(cut_mesh.surface_get_material(0))

func body_surface(points):
	# Record the front and back of the matching base once, in chest bind space.
	var im=Image.create(48,40,false,Image.FORMAT_RGF)
	im.fill(Color(-.016,-.016,0))
	for p in points:
		if p.y<1.27 or p.y>1.635 or absf(p.x)>.214:continue
		var x0=roundi((p.x+.19)*48/.38-.5)
		var y0=roundi((p.y-1.30)*40/.31-.5)
		for y in range(maxi(0,y0-4),mini(40,y0+5)):
			for x in range(maxi(0,x0-4),mini(48,x0+5)):
				var gap=.002*((x-x0)*(x-x0)+(y-y0)*(y-y0))
				var old=im.get_pixel(x,y)
				im.set_pixel(x,y,Color(minf(old.r,p.z+gap),maxf(old.g,p.z-gap),0))
	return ImageTexture.create_from_image(im)

# Socket-space widths measured before portrait_factor. Keep the original
# mesh immutable so swapping heads never accumulates scale or offsets.
var beard_base
var beard_fits={}

func beard_mesh(face,cut):
	if not beard_base:
		var style=preload("res://creator/austria_style.gd")
		beard_base=load_cut("ChiseledBeard.bin",style.SCALE,style.OFFSET)
		beard_base.surface_get_material(0).set_shader_parameter("faceted_study",true)
	var high_temple=cut in [1,2,3,7]
	var key=Vector2i(face,int(high_temple))
	if beard_fits.has(key):return beard_fits[key]
	var arrays=beard_base.surface_get_arrays(0)
	var points=arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var p=points[i]
		var temple=smoothstep(-.047,.007,p.y)
		# The legacy jaws are wider and project further than the Meshy heads.
		var width=[1.12,1.17,1.12,1.024,1.0][face]
		var depth=[1.095,1.14,1.108,1.024,1.0][face]
		p.x*=lerpf(width,1.115 if face<3 else width,temple)
		p.z*=depth
		if face<3:p.y-=.003*(1.-temple)
		if high_temple:p.y+=.015*temple
		points[i]=p
	beard_fits[key]=with_points(beard_base,arrays,points)
	return beard_fits[key]

func fit_short_cut(c,src):
	var factor=Vector3.ONE
	if c.cut==15:
		if c.male_face<3:factor=Vector3(1.155,1.123,1.149)
		elif c.male_face==3:factor=Vector3(1.055,1.0,1.024)
	elif c.current in [12,14]:factor=Vector3(1.075,1.075,1.095)
	elif c.current!=16:return c.hair_fit.fit(c,src)
	if factor==Vector3.ONE:return src
	var arrays=src.surface_get_arrays(0)
	var points=arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():points[i]*=factor
	return with_points(src,arrays,points)

func with_points(src,arrays,points):
	arrays[Mesh.ARRAY_VERTEX]=points
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,src.surface_get_material(0))
	return mesh

func load_cut(file,scale_mm,offset):
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var error=doc.append_from_buffer(FileAccess.get_file_as_bytes("res://creator/"+file),"",state)
	if error!=OK:
		push_error("Unable to read "+file)
		return null
	var root=doc.generate_scene(state)
	var src=root.find_children("*","MeshInstance3D",true,false)[0].mesh
	var a=src.surface_get_arrays(0)
	var pts=a[Mesh.ARRAY_VERTEX]
	for i in pts.size():pts[i]=(pts[i]*scale_mm+offset)*.001
	a[Mesh.ARRAY_VERTEX]=pts
	var cut_mesh=ArrayMesh.new()
	cut_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://creator/honey_hair.gdshader")
	# Embedded GLB maps arrive without mipmaps. Filter the same portrait
	# texture at combat distance, generating the chain once per cached cut.
	var albedo=src.surface_get_material(0).albedo_texture
	if albedo:
		var image=albedo.get_image()
		if image and not image.has_mipmaps() and image.generate_mipmaps()==OK:
			albedo=ImageTexture.create_from_image(image)
	mat.set_shader_parameter("honey",albedo)
	cut_mesh.surface_set_material(0,mat)
	root.free()
	return cut_mesh
