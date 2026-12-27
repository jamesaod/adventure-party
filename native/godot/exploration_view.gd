extends Node3D

var portcullises:={}
var walls:Array[GeometryInstance3D]=[]
var upper_floors:Array[Node3D]=[]
func prepare(scene:Dictionary):
	# Each 3 m exploration cell spans one combat hex. Restore GenerateHouse's storey height.
	var horizontal:float=scene.field.spacing/3.0
	scale=Vector3(horizontal,preload("res://render_scale.gd").AUTHORED_TO_WORLD*2.353889/3.5,horizontal)
	var turf:=ShaderMaterial.new()
	turf.shader=preload("res://exploration_turf.gdshader")
	preload("res://world_maps/ground_texture_controls.gd").new().bind_combat_ground(turf)
	var origin:Vector2=Vector2(scene.field.origin[0],scene.field.origin[1])*scene.field.spacing
	bind_field(turf,origin)
	if not scene.turf.is_empty():add_grass(scene.turf,turf,origin)
	var textures:={}
	for id in scene.textures:
		var image:=Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(scene.textures[id]))==OK:
			image.generate_mipmaps()
			textures[id]=ImageTexture.create_from_image(image)
	for draw in scene.draws:
		var points:=Marshalls.base64_to_raw(draw.pos).to_float32_array()
		var normals:=Marshalls.base64_to_raw(draw.normals).to_float32_array()
		var uv:=Marshalls.base64_to_raw(draw.uv).to_float32_array()
		var colors:=Marshalls.base64_to_raw(draw.colors).to_float32_array()
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0,points.size(),3):
			var j:=int(i/3)
			if normals.is_empty():
				surface.set_smooth_group(-1)
			else:
				surface.set_normal(Vector3(normals[i],normals[i+1],normals[i+2]))
			if not uv.is_empty():surface.set_uv(Vector2(uv[j*2],uv[j*2+1]))
			# Clipped roof tiles carry the same linear RGB as the instanced whole tiles.
			if not colors.is_empty():surface.set_color(Color(colors[j*4],colors[j*4+1],colors[j*4+2]))
			surface.add_vertex(Vector3(points[i],points[i+1],points[i+2]))
		# Preserve splits between adjacent faces, especially thin roof boards and ground boxes.
		if normals.is_empty():surface.generate_normals()
		var mat:=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo=true
		mat.albedo_color=Color(draw.color[0],draw.color[1],draw.color[2],draw.alpha).linear_to_srgb()
		if draw.alpha<1:mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture=textures.get(draw.id)
		if textures.has(draw.get("normalId","")) and not uv.is_empty():
			surface.generate_tangents()
			mat.normal_enabled=true
			mat.normal_texture=textures[draw.normalId]
		if textures.has(draw.get("roughnessId","")):
			mat.roughness_texture=textures[draw.roughnessId]
			mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=surface.commit()
		batch.instance_count=draw.instances.size()
		for i in batch.instance_count:
			var v:Array=draw.instances[i]
			batch.set_instance_transform(i,Transform3D(Vector3(v[0],v[1],v[2]),Vector3(v[4],v[5],v[6]),Vector3(v[8],v[9],v[10]),Vector3(v[12],v[13],v[14])))
			batch.set_instance_color(i,Color(v[16],v[17],v[18]))
		var node:=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.material_override=turf if draw.meadow else mat
		add_child(node)

		if draw.get("gate","")!="":
			portcullises[draw.gate]=node
			node.visible=false
		elif draw.upper:upper_floors.append(node)
		elif not draw.ground:walls.append(node)

func bind_field(mat:ShaderMaterial,origin:Vector2):
	const Outdoor=preload("res://outdoor_view.gd")
	mat.set_shader_parameter("map_origin",origin)
	mat.set_shader_parameter("meadow_noise",Outdoor.meadow_map())
	mat.set_shader_parameter("meadow_amount",Outdoor.MEADOW_DEFAULT*.01)

func add_grass(chunks:Array,turf:ShaderMaterial,origin:Vector2):
	var mesh:=preload("res://outdoor_view.gd").canopy_mesh()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://exploration_grass.gdshader")
	bind_field(mat,origin)
	mat.set_shader_parameter("turf_albedo",turf.get_shader_parameter("combat_grass_texture"))
	mat.set_shader_parameter("turf_gain",turf.get_shader_parameter("grass_luminance_gain"))
	mesh.surface_set_material(0,mat)
	for chunk in chunks:
		var buffer:=Marshalls.base64_to_raw(chunk).to_float32_array()
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=mesh
		batch.instance_count=buffer.size()>>4
		batch.buffer=buffer
		var node:=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func refresh(controller):
	var field:Dictionary=controller.field
	var cut:=false
	for gate in field.get("gates",[]):
		if portcullises.has(gate.id):portcullises[gate.id].visible=not gate.open
	for unit in controller.state.units:
		if unit.get("fled",false) or not unit.alive:continue
		var pos:=preload("res://movement_rules.gd").world(Vector2i(unit.x,unit.y))
		var tile:=Vector2(field.origin[0]+pos.x/field.spacing+0.5,field.origin[1]+pos.z/field.spacing+0.5)
		for gate in field.get("gates",[]):
			if gate.cells.has("%d,%d"%[unit.x,unit.y]):cut=true
		for h in field.homes:
			if Rect2(h.x,h.z,h.width,h.depth).has_point(tile):cut=true
	for node in upper_floors:node.visible=not cut
	for node in walls:node.transparency=0.77 if cut else 0.0
