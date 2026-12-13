extends RefCounted
const Grid = preload("res://procedural_terrain.gd")
var cells: Array[Vector2i] = []
var points: Array[Vector3] = []
var distances: Array[float] = []
var total := 0.0
var base := 0.0
var entrance := Vector3.ZERO
var exit_point := Vector3.ZERO
var incoming := Vector3.RIGHT
var outgoing := Vector3.RIGHT
var min_point := Vector3(INF,0,INF)
var max_point := Vector3(-INF,0,-INF)

static func validate(path: Array) -> String:
	if path.size() < 2: return "Add at least two neighboring hexes."
	if path.size() > 24: return "This test supports up to 24 hexes per path."
	var seen: Dictionary = {}
	for i in path.size():
		if seen.has(path[i]): return "A path cannot revisit a hex."
		if i > 0 and not Grid.DIRECTIONS.has(path[i]-path[i-1]): return "Choose a neighboring hex."
		for j in range(i-1):
			if Grid.DIRECTIONS.has(path[i]-path[j]): return "Leave a hex between separate parts of the path."
		seen[path[i]] = true
	return ""

func _init(path: Array, start_level: float) -> void:
	for cell in path: cells.append(cell)
	base = start_level
	incoming = (Grid.center(cells[1])-Grid.center(cells[0])).normalized()
	outgoing = (Grid.center(cells[-1])-Grid.center(cells[-2])).normalized()
	entrance = Grid.center(cells[0])-incoming*Grid.STEP*0.5
	exit_point = Grid.center(cells[-1])+outgoing*Grid.STEP*0.5
	var controls: Array[Vector3] = [entrance]
	for cell in cells:
		var p := Grid.center(cell)
		controls.append(p)
		min_point.x = minf(min_point.x,p.x-4.5)
		min_point.z = minf(min_point.z,p.z-4.5)
		max_point.x = maxf(max_point.x,p.x+4.5)
		max_point.z = maxf(max_point.z,p.z+4.5)
	controls.append(exit_point)
	for i in range(controls.size()-1):
		var p0 := controls[maxi(0,i-1)]
		var p1 := controls[i]
		var p2 := controls[i+1]
		var p3 := controls[mini(controls.size()-1,i+2)]
		for step in range(8):
			var t := step/8.0
			var point := 0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t)
			append_point(point)
	append_point(exit_point)

func append_point(point: Vector3) -> void:
	if not points.is_empty(): total += points[-1].distance_to(point)
	points.append(point)
	distances.append(total)

func height_at(point: Vector3) -> float:
	point.y = 0
	var best := INF
	var progress := 0.0
	var candidates: Array[Vector3] = []
	for i in range(points.size()-1):
		var delta := points[i+1]-points[i]
		var t := clampf((point-points[i]).dot(delta)/maxf(delta.length_squared(),0.000001),0,1)
		var d := point.distance_squared_to(points[i]+delta*t)
		candidates.append(Vector3(d,lerpf(distances[i],distances[i+1],t),delta.length()))
		if d < best:
			best = d
			progress = lerpf(distances[i],distances[i+1],t)/total
	var sum := 0.0
	var weighted := 0.0
	for candidate in candidates:
		var weight := exp(-(candidate.x-best)/0.12)*candidate.z
		sum += weight
		weighted += weight*candidate.y
	if sum > 0: progress = weighted/sum/total
	# Short flat landings make the sampled cutter meet endpoint platforms exactly.
	progress = clampf((progress*total-0.38)/(total-0.76),0,1)
	progress = progress*progress*(3.0-2.0*progress)
	# Exact flat endpoint boundaries, applied near the relevant end only.
	if point.distance_to(entrance) < Grid.STEP and (point-entrance).dot(incoming) <= 0: progress = 0
	if point.distance_to(exit_point) < Grid.STEP and (point-exit_point).dot(outgoing) >= 0: progress = 1
	return base+progress

func normal_at(point: Vector3) -> Vector3:
	var dx := (height_at(point+Vector3(0.02,0,0))-height_at(point-Vector3(0.02,0,0)))/0.04
	var dz := (height_at(point+Vector3(0,0,0.02))-height_at(point-Vector3(0,0,0.02)))/0.04
	return Vector3(-dx,1,-dz).normalized()

func cutter() -> ArrayMesh:
	# Shared samples cover the ORIGINAL irregular silhouette with a padding margin.
	var nx := ceili((max_point.x-min_point.x)/0.24)
	var nz := ceili((max_point.z-min_point.z)/0.24)
	var vertices := PackedVector3Array()
	var samples := PackedVector3Array()
	for z in range(nz+1):
		for x in range(nx+1):
			var p := Vector3(lerpf(min_point.x,max_point.x,float(x)/nx),0,lerpf(min_point.z,max_point.z,float(z)/nz))
			p.y = height_at(p)
			samples.append(p)
	for z in range(nz):
		for x in range(nx):
			var k := z*(nx+1)+x
			Grid.triangle(vertices,samples[k],samples[k+1],samples[k+nx+2],Vector3.UP)
			Grid.triangle(vertices,samples[k],samples[k+nx+2],samples[k+nx+1],Vector3.UP)
	var perimeter: Array[int] = []
	for x in range(nx+1): perimeter.append(x)
	for z in range(1,nz+1): perimeter.append(z*(nx+1)+nx)
	for x in range(nx-1,-1,-1): perimeter.append(nz*(nx+1)+x)
	for z in range(nz-1,0,-1): perimeter.append(z*(nx+1))
	var middle := (min_point+max_point)*0.5
	middle.y = -40
	for i in perimeter.size():
		var a := samples[perimeter[i]]
		var b := samples[perimeter[(i+1)%perimeter.size()]]
		var low_a := Vector3(a.x,-40,a.z)
		var low_b := Vector3(b.x,-40,b.z)
		var outward := Vector3((a+b).x*0.5-middle.x,0,(a+b).z*0.5-middle.z)
		Grid.triangle(vertices,a,low_a,low_b,outward)
		Grid.triangle(vertices,a,low_b,b,outward)
		Grid.triangle(vertices,middle,low_a,low_b,Vector3.DOWN)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
