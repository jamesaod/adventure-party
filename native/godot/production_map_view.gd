extends Node3D
const Map=preload("res://production_map.gd")
const Move=preload("res://movement_rules.gd")
var field: Dictionary
var patches: Dictionary={}
var floor_mesh: MeshInstance3D
static func world(p: Dictionary) -> Vector3: return Vector3(p.x*1.5/64.0,0,p.y*sqrt(3.0)*0.75/31.5)
func prepare(data: Dictionary) -> void:
	field=data
	floor_mesh=MeshInstance3D.new(); add_child(floor_mesh)
	var material:=StandardMaterial3D.new(); material.vertex_color_use_as_albedo=true; material.cull_mode=BaseMaterial3D.CULL_DISABLED; material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_mesh.material_override=material
	# Continuous dark floor under the hex visibility patches keeps authored borders intact.
	var base_vertices:=PackedVector3Array()
	for space in field.spaces:
		var outline:=PackedVector2Array()
		for point in space.polygon:
			var v:=world(point); outline.append(Vector2(v.x,v.z))
		for index in Geometry2D.triangulate_polygon(outline): base_vertices.append(Vector3(outline[index].x,-0.002,outline[index].y))
	var base_arrays:=[]; base_arrays.resize(Mesh.ARRAY_MAX); base_arrays[Mesh.ARRAY_VERTEX]=base_vertices
	var base:=MeshInstance3D.new(); var base_mesh:=ArrayMesh.new(); base_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base_arrays); base.mesh=base_mesh
	var dark:=StandardMaterial3D.new(); dark.albedo_color=Color("10131a"); dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; dark.cull_mode=BaseMaterial3D.CULL_DISABLED
	base.material_override=dark; add_child(base)
	# Clip tactical cells against authored floor polygons once; no invented stream or disk.
	for cell in Map.cells(field):
		var center:=Move.world(cell); var hex:=PackedVector2Array()
		for side in 6:
			var angle:=deg_to_rad(30+side*60)
			hex.append(Vector2(center.x,center.z)+Vector2(cos(angle),sin(angle))*1.5/sqrt(3.0))
		var parts: Array=[]
		for space in field.spaces:
			var polygon:=PackedVector2Array()
			for p in space.polygon:
				var v:=world(p); polygon.append(Vector2(v.x,v.z))
			parts.append_array(Geometry2D.intersect_polygons(hex,polygon))
		var triangles:=PackedVector3Array()
		for polygon in parts:
			for index in Geometry2D.triangulate_polygon(polygon):
				triangles.append(Vector3(polygon[index].x,0,polygon[index].y))
		patches[Move.key(cell)]=triangles
	for wall in field.walls:
		var a:=world(wall.a); var b:=world(wall.b)
		var mesh:=MeshInstance3D.new(); var box:=BoxMesh.new()
		box.size=Vector3(0.09,3.5,a.distance_to(b)); mesh.mesh=box
		mesh.position=(a+b)*0.5+Vector3(0,1.75,0); mesh.rotation.y=atan2(b.x-a.x,b.z-a.z)
		var stone:=StandardMaterial3D.new(); stone.albedo_color=Color("685c4b") if String(wall.id).begins_with("door-") else Color("827f79")
		mesh.material_override=stone; add_child(mesh)
		preload("res://unit_outlines.gd").register_cover(mesh)
func refresh(session) -> void:
	var vertices:=PackedVector3Array(); var colors:=PackedColorArray()
	for id in patches:
		var p: PackedStringArray=String(id).split(","); var cell:=Vector2i(int(p[0]),int(p[1]))
		var color:=Color("82745d") if session.party_sees(cell) else Color("10131a")
		vertices.append_array(patches[id])
		for _point in patches[id]: colors.append(color)
	var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new()
	if not vertices.is_empty(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	floor_mesh.mesh=mesh
