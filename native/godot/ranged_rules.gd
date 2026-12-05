extends RefCounted
const Move=preload("res://movement_rules.gd")

static func range_band(distance: int, increment: int, maximum: int) -> Dictionary:
	increment=maxi(1,increment if increment!=0 else 7)
	if distance<=increment: return {"distance":distance,"band":"SHORT","penalty":0}
	if distance<=increment*2: return {"distance":distance,"band":"MEDIUM","penalty":-2}
	if distance<=mini(maximum if maximum!=0 else increment*3,increment*3): return {"distance":distance,"band":"LONG","penalty":-4}
	return {"distance":distance,"band":"OUT","penalty":null}

static func point(cell: Vector2i) -> Vector2:
	var p := Move.world(cell)
	return Vector2(p.x,p.z)

static func cell_key(value: String) -> Vector2i:
	var parts := value.split(",")
	return Vector2i(int(parts[0]),int(parts[1]))

static func clear_line(field: Dictionary,from: Vector2i,to: Vector2i) -> bool:
	# Browser standing-tree blockers constrain movement, not architectural LOS.
	if field.get("id")=="outdoor-field": return from!=to
	if field.has("visibility_polygons"): return preload("res://production_map.gd").projectile_clear(field,from,to)
	var a := point(from); var b := point(to)
	if from==to: return false
	# Validation-field solids; production 3D terrain/visibility is not represented here.
	for value in field.blocked:
		var cell := cell_key(value)
		if cell==from or cell==to: return false
		var center := point(cell)
		for side in 6:
			var angle := deg_to_rad(30+side*60)
			var next := angle+PI/3.0
			var p := center+Vector2(cos(angle),sin(angle))*1.5/sqrt(3.0)
			var q := center+Vector2(cos(next),sin(next))*1.5/sqrt(3.0)
			if Geometry2D.segment_intersects_segment(a,b,p,q)!=null: return false
	for edge in field.edges:
		var ends: PackedStringArray=edge.split(":")
		var first := point(cell_key(ends[0])); var second := point(cell_key(ends[1]))
		var center := (first+second)*0.5
		var perpendicular := (second-first).normalized().orthogonal()*sqrt(3.0)/4.0
		if Geometry2D.segment_intersects_segment(a,b,center-perpendicular,center+perpendicular)!=null: return false
	return true
