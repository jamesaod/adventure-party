extends RefCounted
# Hart leather uses both neutral sets of bind measurements and the common 49-bone rig.
const PARTS={"Torso":"HartCoat","Legs":"HartLegs","Boots":"HartBoots","Gloves":"HartGloves","Tassets":"HartGuards"}
const LABELS={"HartCoat":"Hart · cuirass","HartLegs":"Hart · riding breeches","HartBoots":"Hart · high boots","HartGloves":"Hart · gloves","HartGuards":"Hart · hip guards"}
const COLORS={"Quilt":"434040","Pad":"51413b","Hide":"994424","Flank":"683121","Dark":"4a271c","Shadow":"271818","Edge":"c58141","Thread":"e7b478","Brass":"f5bb5a"}
static var textures={}
static var meshes=[{},{}]

static func read_meshes(path,sex):
	var file=FileAccess.open(path+"Hart"+str(sex)+".bin",FileAccess.READ)
	for surface in file.get_32():
		var id=file.get_buffer(file.get_32()).get_string_from_utf8()
		var key=id.get_slice(".",0)
		var n=file.get_32()
		var count=file.get_32()
		var a=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=file.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL]=file.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_TANGENT]=file.get_buffer(n*16).to_float32_array()
		a[Mesh.ARRAY_COLOR]=file.get_buffer(n*16).to_color_array()
		a[Mesh.ARRAY_TEX_UV]=file.get_buffer(n*8).to_vector2_array()
		a[Mesh.ARRAY_BONES]=file.get_buffer(n*16).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS]=file.get_buffer(n*16).to_float32_array()
		a[Mesh.ARRAY_INDEX]=file.get_buffer(count*4).to_int32_array()
		if not meshes[sex].has(key):meshes[sex][key]=ArrayMesh.new()
		var mesh=meshes[sex][key]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_name(mesh.get_surface_count()-1,id)
	file.close()

static func texture(path,name):
	if not textures.has(name):
		var image=Image.new()
		image.load_png_from_buffer(FileAccess.get_file_as_bytes(path+"Hart"+name+".bin"))
		image.generate_mipmaps(name.ends_with("Normal"))
		textures[name]=ImageTexture.create_from_image(image)
	return textures[name]

static func material(path,finish):
	var m=StandardMaterial3D.new()
	m.resource_name=finish
	m.albedo_color=Color(COLORS[finish])
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.roughness=.55
	if finish=="Brass":
		m.metallic=.44
		m.roughness=.32
	elif finish in ["Dark","Hide","Flank","Quilt","Pad"]:
		var cloth=finish in ["Quilt","Pad"]
		var grain="linen" if cloth else "grain"
		m.albedo_texture=texture(path,grain+"Albedo")
		m.normal_enabled=true
		m.normal_texture=texture(path,grain+"Normal")
		m.normal_scale=.56 if cloth else .40
		m.roughness_texture=texture(path,grain+"Rough")
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness=1. if cloth else .86
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

static func install(c,path="res://creator/"):
	c.spec.hart=c.spec.leather.duplicate()
	c.spec.hart.merge(PARTS,true)
	c.spec.labels.merge(LABELS)
	for slot in PARTS:
		var key=PARTS[slot]
		var tail={"Torso":4,"Legs":3,"Boots":1}.get(slot,0)
		c.spec.slots[slot].insert(c.spec.slots[slot].size()-tail,key)
		c.spec.maleParts.append(key)
	for sex in 2:
		if meshes[sex].is_empty():read_meshes(path,sex)
		for key in meshes[sex]:
			var base=c.variants[sex].BaseTorso
			var item=MeshInstance3D.new()
			item.name="Part_"+("Male" if sex else "")+key
			item.mesh=meshes[sex][key]
			item.skin=base.skin
			item.visible=false
			base.get_parent().add_child(item)
			item.skeleton=NodePath("..")
			c.variants[sex][key]=item
			if not sex:c.parts[key]=item
			for j in item.mesh.get_surface_count():
				var id=item.mesh.surface_get_name(j)
				var finish=id.get_slice(".",1)
				if finish=="Skin":id="Head.face"
				if not c.surfaces.has(id):
					var mat=material(path,finish)
					c.surfaces[id]=[mat,mat.albedo_color]
				item.set_surface_override_material(j,c.surfaces[id][0])
	for channel in [["Hart leather",["Hide","Flank"]],["Hart straps",["Dark"]],["Hart lining",["Pad","Quilt"]],["Hart trim",["Edge","Thread"]],["Hart hardware",["Brass"]]]:
		var ids=[]
		for id in c.surfaces:
			if id.begins_with("Hart") and id.get_slice(".",1) in channel[1]:ids.append(id)
		if ids:c.spec.channels.append([channel[0],ids])
