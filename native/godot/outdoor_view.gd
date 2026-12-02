extends Node3D
const Field=preload("res://outdoor_field.gd")
# Native presentation adjustment; source-to-hex calibration remains in map data.
const TREE_PRESENTATION_SCALE=1.0
const TREEGEN_TEST=preload("res://treegen_forest.gd")
var treegen_test_enabled: bool=TREEGEN_TEST.ENABLED
var tree_materials=preload("res://tree_materials.gd").new()
var grass_contacts=preload("res://grass_contact_mask.gd").new()
var map_data: Dictionary
var water_effects: Node3D
var season: String="Summer"
func prepare(field: Dictionary) -> void:
	map_data=field
	var image:=Image.create_from_data(int(field.size),int(field.size),false,Image.FORMAT_RGBAF,FileAccess.get_file_as_bytes("res://generated/outdoor/stream.bin"))
	var texture:=ImageTexture.create_from_image(image)
	var wear_texture:=ImageTexture.create_from_image(Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes("res://generated/outdoor/wear.bin")))
	var bounds: Dictionary=field.render_bounds
	var center:=Vector3((bounds.left+bounds.right)*0.5,0,(bounds.top+bounds.bottom)*0.5)
	var plane:=PlaneMesh.new(); plane.size=Vector2(bounds.right-bounds.left,bounds.bottom-bounds.top); plane.subdivide_width=int(plane.size.x*8)-1; plane.subdivide_depth=int(plane.size.y*8)-1
	var arrays:=plane.get_mesh_arrays(); var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:=PackedVector3Array(); normals.resize(vertices.size())
	for i in vertices.size():
		vertices[i]+=center
		var p:=vertices[i]; vertices[i].y=Field.elevation(p.x,p.z)
		normals[i]=Vector3(-(Field.elevation(p.x+0.125,p.z)-Field.elevation(p.x-0.125,p.z))/0.25,1,-(Field.elevation(p.x,p.z+0.125)-Field.elevation(p.x,p.z-0.125))/0.25).normalized()
	arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_NORMAL]=normals
	var ground:=MeshInstance3D.new(); var mesh:=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays); ground.mesh=mesh
	var material:=ShaderMaterial.new(); material.shader=load("res://outdoor_ground.gdshader"); material.set_shader_parameter("channel",texture); material.set_shader_parameter("stream_bounds",Field.field_bounds); material.set_shader_parameter("wear_map",wear_texture)
	material.set_shader_parameter("grass",load("res://generated/outdoor/grass-short-v1.png")); material.set_shader_parameter("soil",load("res://generated/outdoor/dirt-path-v1.png")); ground.material_override=material; add_child(ground)
	var water:=MeshInstance3D.new(); water.mesh=mesh
	var wet:=ShaderMaterial.new(); wet.shader=load("res://outdoor_water.gdshader"); wet.set_shader_parameter("channel",texture); wet.set_shader_parameter("stream_bounds",Field.field_bounds); wet.set_shader_parameter("water_level",float(field.settings.level)); wet.set_shader_parameter("vertical_scale",preload("res://render_scale.gd").AUTHORED_TO_WORLD); wet.set_shader_parameter("shore_map",ImageTexture.create_from_image(Image.create_from_data(int(field.size),int(field.size),false,Image.FORMAT_RF,FileAccess.get_file_as_bytes("res://generated/outdoor/shore.bin")))); wet.set_shader_parameter("soil",load("res://generated/outdoor/dirt-path-v1.png")); wet.set_shader_parameter("flow_speed",float(field.settings.speed)); wet.set_shader_parameter("fringe_strength",float(field.settings.ripple)); wet.set_shader_parameter("fringe_opacity",0.50); water.material_override=wet; water.name="Water"; water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(water)
	water_effects=preload("res://water_effects.gd").new(); water.add_child(water_effects); water_effects.prepare(texture)
	wet.set_shader_parameter("contact_map",water_effects.contact_mask.texture)
	add_vegetation()

func add_vegetation() -> void:
	var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/grass.json"))
	var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX)
	var positions:=PackedVector3Array(); var normals:=PackedVector3Array(); var uv:=PackedVector2Array()
	for i in range(0,definition.position.size(),3): positions.append(Vector3(definition.position[i],definition.position[i+1],definition.position[i+2])); normals.append(Vector3(definition.normal[i],definition.normal[i+1],definition.normal[i+2]))
	for i in range(0,definition.uv.size(),2): uv.append(Vector2(definition.uv[i],definition.uv[i+1]))
	arrays[Mesh.ARRAY_VERTEX]=positions; arrays[Mesh.ARRAY_NORMAL]=normals; arrays[Mesh.ARRAY_TEX_UV]=uv; arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(definition.index)
	var mesh:=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material:=ShaderMaterial.new(); material.shader=load("res://outdoor_grass.gdshader"); material.set_shader_parameter("unit_clearance",grass_contacts.texture); mesh.surface_set_material(0,material)
	var roots:=FileAccess.get_file_as_bytes("res://generated/outdoor/grass-instances.bin").to_float32_array()
	var chunks: Dictionary={}
	for i in range(0,roots.size(),5):
		var x:=roots[i]; var z:=roots[i+2]; var seed:=roots[i+3]
		var key:=Vector2i(int(floor(x/8)),int(floor(z/8)))
		if not chunks.has(key): chunks[key]=[]
		var field_value:=clampf(roots[i+4],0.0,1.0)
		# Retain the established footprint; restore independent height variation.
		var width:=0.28+seed*0.12
		var basis:=Basis(Vector3.UP,seed*TAU).scaled(Vector3(width,0.22*lerpf(0.65,1.35,field_value),width))
		chunks[key].append([Transform3D(basis,Vector3(x,roots[i+1]*preload("res://render_scale.gd").AUTHORED_TO_WORLD,z)),Color(seed,field_value,0,1)])
	var grass_root:=Node3D.new(); grass_root.name="Grass"; add_child(grass_root)
	for key in chunks:
		var transforms: Array=chunks[key]
		var batch:=MultiMesh.new(); batch.transform_format=MultiMesh.TRANSFORM_3D; batch.mesh=mesh; batch.use_custom_data=true; batch.instance_count=transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i,transforms[i][0])
			batch.set_instance_custom_data(i,transforms[i][1])
		var instance:=MultiMeshInstance3D.new(); instance.multimesh=batch; instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; grass_root.add_child(instance)
	set_season("Summer")

func set_season(value: String) -> bool:
	if value not in ["Summer","Fall","Winter"]:return false
	var previous:=get_node_or_null("Trees")
	if previous and value==season:return true
	# Build the replacement before removing the current forest. Only the active season is retained.
	var trees:=Node3D.new();trees.name="Trees"
	var next_materials=preload("res://tree_materials.gd").new()
	if tree_materials!=null:next_materials.cover_materials=tree_materials.cover_materials
	for site_index in map_data.trees.size():
		var site: Dictionary=map_data.trees[site_index]
		var species:String=site.species
		var suffix: String="" if value=="Summer" else "/"+value.to_lower()
		var asset_path: String=TREEGEN_TEST.asset_path(site_index,value) if treegen_test_enabled else "res://generated/outdoor/"+species+suffix+"/tree.gltf"
		var scene=load(asset_path)
		if not scene is PackedScene:
			trees.free();return false
		var tree:Node3D=scene.instantiate()
		tree.scale=Vector3.ONE*(TREEGEN_TEST.WORLD_SCALE if treegen_test_enabled else float(map_data.tree_scale_per_hex)*1.5*TREE_PRESENTATION_SCALE)
		tree.set_meta("tree_asset",asset_path)
		tree.position=Vector3(site.x,Field.elevation(site.x,site.z),site.z);tree.rotation.y=site.yaw
		trees.add_child(tree)
		for child in tree.find_children("*","MeshInstance3D",true,false):next_materials.prepare(child,species,value=="Winter")
	if previous:
		remove_child(previous);previous.free()
	add_child(trees);tree_materials=next_materials;season=value
	return true

func _process(_delta: float) -> void:
	if get_parent() and get_parent().get("views")!=null:
		grass_contacts.update_actors(get_parent().views.values())

func _exit_tree() -> void:
	grass_contacts.free()



