extends RefCounted
const Grid = preload("res://procedural_terrain.gd")
const STRIDE := 0.85
const BASE := -0.10
var source: Mesh
var rock: Material
var grass: Material
var path_surfaces: Dictionary = {}
var path_cutters: Dictionary = {}
var source_faces := PackedVector3Array()

func _init(mesh: Mesh, rock_material: Material, grass_material: Material) -> void:
	source = mesh
	rock = rock_material
	grass = grass_material

func columns(group: CSGCombiner3D, cells: Array, level: float) -> void:
	for cell in cells:
		# Repeat intact columns with overlap, never stretch or reconstruct their sides.
		for course in range(ceili((level-BASE)/STRIDE)+1):
			var node := CSGMesh3D.new()
			node.mesh = source
			node.material = rock
			node.position = Grid.center(cell)+Vector3(0,BASE+course*STRIDE,0)
			group.add_child(node)
			for vertex in source.get_faces(): source_faces.append(vertex+node.position)

func plane_cut(group: CSGCombiner3D, origin: Vector3, axis: Vector3, slope: float, height: float) -> void:
	var vertices := PackedVector3Array()
	var width := 30.0
	var side := Vector3(-axis.z,0,axis.x)
	var p: Array[Vector3] = []
	for y in range(2):
		for z in [-1,1]:
			for x in [-1,1]:
				var point: Vector3 = origin+axis*x*width+side*z*width
				point.y = height+slope*x*width if y == 1 else -40.0
				p.append(point)
	# Outward winding for a closed half-space cutter.
	for face in [[0,1,3,2,Vector3.DOWN],[4,6,7,5,Vector3.UP],[0,4,5,1,-side],[2,3,7,6,side],[0,2,6,4,-axis],[1,5,7,3,axis]]:
		Grid.triangle(vertices,p[face[0]],p[face[1]],p[face[2]],face[4])
		Grid.triangle(vertices,p[face[0]],p[face[2]],p[face[3]],face[4])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var cutter := CSGMesh3D.new()
	cutter.mesh = mesh
	cutter.material = grass
	cutter.operation = CSGShape3D.OPERATION_INTERSECTION
	group.add_child(cutter)

func build(host: Node3D, cells: Dictionary, ramps: Dictionary, merge: bool) -> ArrayMesh:
	source_faces.clear()
	path_surfaces.clear()
	path_cutters.clear()
	for anchor in ramps:
		if ramps[anchor].has("path"):
			var surface = preload("res://path_ramp_surface.gd").new(ramps[anchor].path,ramps[anchor].base)
			path_surfaces[anchor] = surface
			path_cutters[anchor] = surface.cutter()
	var root: Node3D = CSGCombiner3D.new() if merge else Node3D.new()
	if merge:
		root.layers = 1 << 19
		root.calculate_tangents = false
	var groups: Array[CSGCombiner3D] = []
	for cell in cells:
		var group := CSGCombiner3D.new()
		group.layers = 1 << 19
		group.calculate_tangents = false
		columns(group,[cell],cells[cell])
		plane_cut(group,Grid.center(cell),Vector3.RIGHT,0,cells[cell])
		# Trim a receiving platform's overlap by the SAME plane as its incoming ramp.
		for anchor in ramps:
			var spec: Dictionary = ramps[anchor]
			if spec.has("path"):
				var end_dir: Vector2i = spec.path[-1]-spec.path[-2]
				var end: Vector2i = spec.path[-1]+end_dir
				var delta: Vector2i = cell-end
				if maxi(maxi(absi(delta.x),absi(delta.y)),absi(delta.x+delta.y)) <= 1 and is_equal_approx(cells[cell],spec.base+1):
					add_path_cut(group,path_cutters[anchor])
				continue
			var dir: Vector2i = Grid.DIRECTIONS[spec.direction]
			var end: Vector2i = anchor+dir*int(spec.length)
			var delta: Vector2i = cell-end
			var near := maxi(maxi(absi(delta.x),absi(delta.y)),absi(delta.x+delta.y)) <= 1
			var axis := Grid.center(dir).normalized()
			if near and is_equal_approx(cells[cell],spec.base+1) and (Grid.center(cell)-Grid.center(end)).dot(axis) >= -0.01:
				plane_cut(group,Grid.center(anchor),axis,1.0/(spec.length*Grid.STEP),spec.base+0.5/spec.length)
		root.add_child(group)
		groups.append(group)
	for anchor in ramps:
		var spec: Dictionary = ramps[anchor]
		var group := CSGCombiner3D.new()
		group.layers = 1 << 19
		group.calculate_tangents = false
		columns(group,Grid.footprint(anchor,spec),spec.base+1)
		if spec.has("path"):
			add_path_cut(group,path_cutters[anchor])
		else:
			var axis := Grid.center(Grid.DIRECTIONS[spec.direction]).normalized()
			var slope: float = 1.0/(spec.length*Grid.STEP)
			plane_cut(group,Grid.center(anchor),axis,slope,spec.base+0.5/spec.length)
			plane_cut(group,Grid.center(anchor),axis,0,spec.base+1)
		root.add_child(group)
		groups.append(group)
	host.add_child(root)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	var result: ArrayMesh
	if merge: result = root.bake_static_mesh()
	else:
		result = ArrayMesh.new()
		for group in groups:
			var mesh := group.bake_static_mesh()
			for i in mesh.get_surface_count():
				result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(i))
				result.surface_set_material(result.get_surface_count()-1,mesh.surface_get_material(i))
	root.free()
	return result

func correct_cap_normals(input: ArrayMesh, cells: Dictionary, ramps: Dictionary) -> ArrayMesh:
	var planes: Array[Vector3] = [] # y = x*plane.x + z*plane.z + plane.y
	for level in cells.values(): planes.append(Vector3(0,float(level),0))
	for anchor in ramps:
		var spec: Dictionary = ramps[anchor]
		if spec.has("path"):
			planes.append(Vector3(0,spec.base,0))
			planes.append(Vector3(0,spec.base+1,0))
			continue
		var axis := Grid.center(Grid.DIRECTIONS[spec.direction]).normalized()
		var gradient: Vector3 = axis/(spec.length*Grid.STEP)
		planes.append(Vector3(gradient.x,spec.base+0.5/spec.length-gradient.dot(Grid.center(anchor)),gradient.z))
		planes.append(Vector3(0,spec.base+1,0))
	var result := ArrayMesh.new()
	for surface in input.get_surface_count():
		var arrays := input.surface_get_arrays(surface)
		if input.surface_get_material(surface) == grass:
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in range(0,vertices.size(),3):
				var best := INF
				var normal := Vector3.UP
				for plane in planes:
					var error := 0.0
					for j in range(3):
						var v := vertices[i+j]
						error = maxf(error,absf(v.y-plane.x*v.x-plane.z*v.z-plane.y))
					if error < best:
						best = error
						normal = Vector3(-plane.x,1,-plane.z).normalized()
				var path_surface: RefCounted = null
				var midpoint := (vertices[i]+vertices[i+1]+vertices[i+2])/3.0
				for surface_field in path_surfaces.values():
					var error: float = absf(midpoint.y-surface_field.height_at(midpoint))
					if error < best+0.002 and error < 0.04:
						best = error
						path_surface = surface_field
				for j in range(3):
					normals[i+j] = path_surface.normal_at(vertices[i+j]) if path_surface != null else normal
			arrays[Mesh.ARRAY_NORMAL] = normals
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(surface,input.surface_get_material(surface))
	return result

func add_path_cut(group: CSGCombiner3D, mesh: Mesh) -> void:
	var cutter := CSGMesh3D.new()
	cutter.mesh = mesh
	cutter.material = grass
	cutter.operation = CSGShape3D.OPERATION_INTERSECTION
	group.add_child(cutter)
