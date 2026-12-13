extends RefCounted

static func run() -> Array[String]:
	var failures: Array[String] = []
	var origin := Vector3.ZERO
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	var y := Vector3.UP
	var expected := Vector3(1,1,0).normalized()
	# Identical corner geometry with one versus three floor triangles.
	for split in [false,true]:
		var faces := PackedVector3Array()
		if split:
			var p := Vector3(0.67,0,0.33)
			var q := Vector3(0.33,0,0.67)
			faces.append_array(PackedVector3Array([origin,x,p,origin,p,q,origin,q,z]))
		else:
			faces.append_array(PackedVector3Array([origin,x,z]))
		faces.append_array(PackedVector3Array([origin,z,y]))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = faces
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var finished: ArrayMesh = preload("res://mesh_finish.gd").finish(mesh)
		var before := mesh.get_faces()
		var after := finished.get_faces()
		if before.size() != after.size(): failures.append("Finishing must not remove geometry")
		for i in mini(before.size(),after.size()):
			if before[i].distance_to(after[i]) > 0.000001: failures.append("Finishing moved geometry: " + str(before[i].distance_to(after[i])))
		var output := finished.surface_get_arrays(0)
		for i in faces.size():
			if faces[i] == origin and output[Mesh.ARRAY_NORMAL][i].distance_to(expected) > 0.0001:
				failures.append("Corner lighting must be independent of triangle subdivision")
	return failures
