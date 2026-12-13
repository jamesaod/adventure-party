extends RefCounted

# CSG's unweighted face-normal average overweights tiny boolean-cut slivers.
# Corner-angle weighting is independent of how a flat polygon was triangulated.
static func finish(input: Mesh) -> ArrayMesh:
	if input == null: return null
	var sums: Dictionary = {}
	var points: Dictionary = {}
	var adjacent: Dictionary = {}
	var surfaces: Array = []
	for surface in range(input.get_surface_count()):
		var arrays := input.surface_get_arrays(surface)
		surfaces.append(arrays)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			for i in vertices.size(): indices.append(i)
		for t in range(0,indices.size(),3):
			var ids := [indices[t],indices[t+1],indices[t+2]]
			var normal := (vertices[ids[2]]-vertices[ids[0]]).cross(vertices[ids[1]]-vertices[ids[0]]).normalized()
			for corner in range(3):
				var a := vertices[ids[corner]]
				var b := vertices[ids[(corner+1)%3]]
				var c := vertices[ids[(corner+2)%3]]
				var key := a.snapped(Vector3.ONE * 0.00001)
				var angle := acos(clampf((b-a).normalized().dot((c-a).normalized()),-1,1))
				sums[key] = sums.get(key,Vector3.ZERO) + normal * angle
				points[key] = a
				if not adjacent.has(key): adjacent[key] = {}
				adjacent[key][b.snapped(Vector3.ONE*0.00001)] = b
				adjacent[key][c.snapped(Vector3.ONE*0.00001)] = c
	var cavity: Dictionary = {}
	for key in points:
		var normal: Vector3 = sums[key].normalized()
		var sum := 0.0
		var count := 0
		for other in adjacent[key].values():
			var delta: Vector3 = other-points[key]
			if delta.length_squared() > 0.00000001:
				sum += delta.normalized().dot(normal)
				count += 1
		cavity[key] = clampf(sum / maxf(count,1) * 3.0,0,1)
	var result := ArrayMesh.new()
	for arrays in surfaces:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		for vertex in vertices:
			var key := vertex.snapped(Vector3.ONE*0.00001)
			normals.append(sums[key].normalized())
			colors.append(Color(cavity[key],0,0,1))
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		# Existing tangents no longer describe these corrected normals. Shader uses world projection.
		arrays[Mesh.ARRAY_TANGENT] = null
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var surface_index := result.get_surface_count()-1
		result.surface_set_material(surface_index,input.surface_get_material(surface_index))
	return result
