extends RefCounted

const RADIUS := 0.78
const STEP := 1.3509996299037243 # sqrt(3) * radius
const LEVEL_HEIGHT := 1.0
const DIRECTIONS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
const BOTTOM := -0.05
static var rock_profiles: Dictionary = {}

static func center(cell: Vector2i) -> Vector3:
	return Vector3(STEP*(cell.x+cell.y*0.5),0,1.5*RADIUS*cell.y)

static func footprint(anchor: Vector2i, spec: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if spec.has("path"):
		for cell in spec.path: result.append(cell)
		return result
	for i in int(spec.length): result.append(anchor+DIRECTIONS[int(spec.direction)]*i)
	return result

static func field(cells: Dictionary, ramps: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for cell in cells:
		if float(cells[cell]) > 0: result[cell] = {"level":float(cells[cell])}
	for anchor in ramps:
		var spec: Dictionary = ramps[anchor]
		var entry := {"anchor":anchor,"direction":int(spec.direction),"length":int(spec.length),"base":float(spec.base)}
		for cell in footprint(anchor,spec): result[cell] = entry
	return result

static func height_at(entry: Dictionary, point: Vector3) -> float:
	if entry.has("level"): return float(entry.level)*LEVEL_HEIGHT
	var direction := center(DIRECTIONS[int(entry.direction)]).normalized()
	var along := (point-center(entry.anchor)).dot(direction)
	return (float(entry.base)+clampf((along+STEP*0.5)/(int(entry.length)*STEP),0,1))*LEVEL_HEIGHT

static func corner(cell: Vector2i, index: int) -> Vector3:
	var angle := deg_to_rad(30.0+60.0*posmod(index,6))
	# Quantize shared coordinates identically, avoiding floating cracks after rotation.
	return (center(cell)+Vector3(cos(angle),0,sin(angle))*RADIUS).snapped(Vector3.ONE*0.000001)

static func triangle(vertices: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, desired: Vector3) -> void:
	var normal := (c-a).cross(b-a)
	if normal.length_squared() < 0.000000000001: return
	vertices.append(a)
	if normal.dot(desired) > 0:
		vertices.append(b); vertices.append(c)
	else:
		vertices.append(c); vertices.append(b)

static func build(cells: Dictionary, ramps: Dictionary, remove_internal: bool = true, rocky: bool = true) -> ArrayMesh:
	var tiles := field(cells,ramps)
	var vertices := PackedVector3Array()
	var top_ranges: Array[Vector2i] = []
	for cell in tiles:
		var entry: Dictionary = tiles[cell]
		var middle := center(cell)
		middle.y = height_at(entry,middle)
		for edge in range(6):
			var a := corner(cell,edge-1)
			var b := corner(cell,edge)
			a.y = height_at(entry,a)
			b.y = height_at(entry,b)
			var begin := vertices.size()
			triangle(vertices,middle,a,b,Vector3.UP)
			top_ranges.append(Vector2i(begin,vertices.size()))
			var bottom_a := Vector3(a.x,BOTTOM,a.z)
			var bottom_b := Vector3(b.x,BOTTOM,b.z)
			triangle(vertices,Vector3(middle.x,BOTTOM,middle.z),bottom_a,bottom_b,Vector3.DOWN)
			var neighbor: Vector2i = cell+DIRECTIONS[edge]
			var low_a := BOTTOM
			var low_b := BOTTOM
			if remove_internal and tiles.has(neighbor):
				low_a = height_at(tiles[neighbor],a)
				low_b = height_at(tiles[neighbor],b)
			var da := a.y-low_a
			var db := b.y-low_b
			if da <= 0.000001 and db <= 0.000001: continue
			# If two different slopes cross, keep only the exposed triangular portion.
			if da < 0:
				var t := -da/(db-da)
				a = a.lerp(b,t)
				low_a = a.y
			elif db < 0:
				var t := da/(da-db)
				b = a.lerp(b,t)
				low_b = b.y
			bottom_a = Vector3(a.x,minf(a.y,low_a),a.z)
			bottom_b = Vector3(b.x,minf(b.y,low_b),b.z)
			var outward := center(DIRECTIONS[edge]).normalized()
			if rocky:
				rock_wall(vertices,a,b,bottom_a,bottom_b,outward,edge)
			else:
				triangle(vertices,a,bottom_a,bottom_b,outward)
				triangle(vertices,a,bottom_b,b,outward)
	if vertices.is_empty(): return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var top_mask := PackedVector2Array()
	top_mask.resize(vertices.size())
	for span in top_ranges:
		for i in range(span.x,span.y): top_mask[i] = Vector2(1,0)
	arrays[Mesh.ARRAY_TEX_UV2] = top_mask
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func relief(face: int, u: float, y: float) -> float:
	if rock_profiles.is_empty():
		rock_profiles = JSON.parse_string(FileAccess.get_file_as_string("res://rock-wall-profiles.json"))
	var rows: Array = rock_profiles.faces[face]
	var x := clampf(u,0,1)*(int(rock_profiles.width)-1)
	var v := fposmod(y,1.0)*(int(rock_profiles.height)-1)
	var ix := mini(int(x),int(rock_profiles.width)-2)
	var iy := mini(int(v),int(rock_profiles.height)-2)
	var a := lerpf(float(rows[iy][ix]),float(rows[iy][ix+1]),x-ix)
	var b := lerpf(float(rows[iy+1][ix]),float(rows[iy+1][ix+1]),x-ix)
	# Continuous repetition between metre-high source courses.
	var seam := smoothstep(0.0,0.035,minf(fposmod(y,1.0),1.0-fposmod(y,1.0)))
	return lerpf(a,b,v-iy)*seam

static func rock_wall(vertices: PackedVector3Array, a: Vector3, b: Vector3, low_a: Vector3, low_b: Vector3, outward: Vector3, face: int) -> void:
	var columns := 16
	var rows := maxi(2,ceili(maxf(a.y-low_a.y,b.y-low_b.y)*32.0))
	var points := PackedVector3Array()
	for j in range(rows+1):
		var t := float(j)/rows
		for i in range(columns+1):
			var u := float(i)/columns
			var upper := a.lerp(b,u)
			var lower := low_a.lerp(low_b,u)
			var point := lower.lerp(upper,t)
			var margin := minf(point.y-lower.y,upper.y-point.y)
			var border := smoothstep(0.0,0.08,minf(u,1.0-u))*smoothstep(0.0,0.10,margin)
			point += outward*relief(face,u,point.y)*border
			points.append(point)
	for j in range(rows):
		for i in range(columns):
			var k := j*(columns+1)+i
			triangle(vertices,points[k],points[k+1],points[k+columns+2],outward)
			triangle(vertices,points[k],points[k+columns+2],points[k+columns+1],outward)
