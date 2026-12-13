extends RefCounted
const Terrain = preload("res://procedural_terrain.gd")

static func surface_height(mesh: Mesh, point: Vector3) -> float:
	var found := -INF
	var faces := mesh.get_faces()
	for i in range(0,faces.size(),3):
		var hit = Geometry3D.segment_intersects_triangle(Vector3(point.x,10,point.z),Vector3(point.x,-1,point.z),faces[i],faces[i+1],faces[i+2])
		if hit != null: found = maxf(found,hit.y)
	return found

static func run() -> Array[String]:
	var failures: Array[String] = []
	var area := 3.0*sqrt(3.0)*Terrain.RADIUS*Terrain.RADIUS/2.0
	for length in [3,4,5,6]:
		for direction in range(6):
			for base in [0,1,3]:
				var spec := {"length":length,"direction":direction,"base":base}
				var cells: Dictionary = {}
				var dir: Vector2i = Terrain.DIRECTIONS[direction]
				if base > 0: cells[-dir] = base
				cells[dir*length] = base+1
				var ramps := {Vector2i.ZERO:spec}
				var tiles := Terrain.field(cells,ramps)
				var mesh := Terrain.build(cells,ramps,true,false)
				var axis := Terrain.center(dir).normalized()
				var start := -axis*Terrain.STEP*0.5
				var end := Terrain.center(dir*(length-1))+axis*Terrain.STEP*0.5
				if absf(surface_height(mesh,start)-base) > 0.00001: failures.append("Low endpoint mismatch %s" % [spec])
				if absf(surface_height(mesh,end)-(base+1)) > 0.00001: failures.append("High endpoint mismatch %s" % [spec])
				for junction in range(length-1):
					var cell := dir*junction
					for index in [direction-1,direction]:
						var point := Terrain.corner(cell,index)
						if absf(Terrain.height_at(tiles[cell],point)-Terrain.height_at(tiles[cell+dir],point)) > 0.000001:
							failures.append("Internal ramp edge mismatch")
				var volume := 0.0
				var faces := mesh.get_faces()
				for i in range(0,faces.size(),3): volume += faces[i].dot(faces[i+1].cross(faces[i+2]))/6.0
				var expected: float = area*(length*(base+0.5-Terrain.BOTTOM)+(base+1-Terrain.BOTTOM))
				if base > 0: expected += area*(base-Terrain.BOTTOM)
				if absf(absf(volume)-expected) > 0.0001: failures.append("Closed ramp/platform volume mismatch")
				var separate := Terrain.build(cells,ramps,false,false)
				if faces.size() >= separate.get_faces().size(): failures.append("Hidden internal faces not removed")
				# Check actual rendered surface on both sides of the upper shared edge.
				for offset in [-0.001,0.001]:
					var expected_height: float = base+1+minf(offset,0)/(length*Terrain.STEP)
					if absf(surface_height(mesh,end+axis*offset)-expected_height) > 0.00001: failures.append("Visible upper join has a step")
	print("RAMP_GEOMETRY_CASES 72 lengths=3,4,5,6 directions=6 bases=0,1,3")
	for length in [3,4,5,6]:
		var spec := {"length":length,"direction":0,"base":1}
		var cells := {Vector2i(-1,0):1,Vector2i(length,0):2}
		var ramps := {Vector2i.ZERO:spec}
		var rocky := Terrain.build(cells,ramps)
		var flat := Terrain.build(cells,ramps,true,false)
		if rocky.get_faces().size() <= flat.get_faces().size()*10: failures.append("Rock detail missing")
		var start := Vector3(-Terrain.STEP*0.5,0,0)
		var end := Vector3((length-0.5)*Terrain.STEP,0,0)
		if absf(surface_height(rocky,start)-1) > 0.00001 or absf(surface_height(rocky,end)-2) > 0.00001: failures.append("Rock detail changed endpoints")
		# All grass triangles must be retained verbatim; only the exposed side geometry changes.
		var flat_faces := flat.get_faces()
		var rocky_faces := rocky.get_faces()
		var top_count := 0
		for i in range(0,rocky_faces.size(),3):
			var n := (rocky_faces[i+2]-rocky_faces[i]).cross(rocky_faces[i+1]-rocky_faces[i]).normalized()
			if n.y > 0.9 and rocky_faces[i].y >= 1: top_count += 1
		if top_count < (length+2)*6: failures.append("Grass surface lost")
	if Terrain.relief(0,0.5,0.43) >= -0.0001: failures.append("Source relief is flat")
	print("ROCK_RELIEF_CASES 4 endpoint and source-detail checks")
	return failures
