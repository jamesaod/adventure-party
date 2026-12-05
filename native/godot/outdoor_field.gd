extends RefCounted
static var values:=PackedFloat32Array()
static var field_size:=1024
static var field_bounds:=Vector4(-64,-64,128,128)
static var wear:=PackedByteArray()
static func load_field() -> Dictionary:
	var field: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/map.json"))
	wear=FileAccess.get_file_as_bytes("res://generated/outdoor/wear.bin")
	# Remove procedural bare-patch colour/plant exclusion, retain basin depth and slopes.
	for i in range(0,wear.size(),4):wear[i]=0
	values=FileAccess.get_file_as_bytes("res://generated/outdoor/stream.bin").to_float32_array()
	field_size=int(field.size)
	field_bounds=Vector4(field.bounds[0],field.bounds[1],field.bounds[2],field.bounds[3])
	assert(values.size()==field_size*field_size*4)
	place_trees(field,[],0)
	return field
static func sample(x: float,z: float) -> Vector2:
	if x<field_bounds.x or z<field_bounds.y or x>field_bounds.x+field_bounds.z or z>field_bounds.y+field_bounds.w: return Vector2.ZERO
	var fx: float=(x-field_bounds.x)/field_bounds.z*field_size-0.5; var fz: float=(z-field_bounds.y)/field_bounds.w*field_size-0.5
	var ix:=int(floor(fx)); var iz:=int(floor(fz)); var u:=fx-ix; var v:=fz-iz
	var result:=Vector2.ZERO
	for c in 2:
		var a:=values[(clampi(iz,0,field_size-1)*field_size+clampi(ix,0,field_size-1))*4+c]
		var b:=values[(clampi(iz,0,field_size-1)*field_size+clampi(ix+1,0,field_size-1))*4+c]
		var d:=values[(clampi(iz+1,0,field_size-1)*field_size+clampi(ix,0,field_size-1))*4+c]
		var e:=values[(clampi(iz+1,0,field_size-1)*field_size+clampi(ix+1,0,field_size-1))*4+c]
		result[c]=lerpf(lerpf(a,b,u),lerpf(d,e,u),v)
	return result
static func elevation(x: float,z: float) -> float:
	var s:=sample(x,z)
	var blend:=maxf(smoothstep(0,0.14,s.x),smoothstep(0,0.02,s.y))
	var fx: float=(x+64)*8-0.5; var fz: float=(z+64)*8-0.5
	var ix:=int(floor(fx)); var iz:=int(floor(fz)); var u:=fx-ix; var v:=fz-iz
	var a:=wear[(clampi(iz,0,1023)*1024+clampi(ix,0,1023))*4+1]/255.0
	var b:=wear[(clampi(iz,0,1023)*1024+clampi(ix+1,0,1023))*4+1]/255.0
	var c:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix,0,1023))*4+1]/255.0
	var d:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix+1,0,1023))*4+1]/255.0
	return (-0.1524*lerpf(lerpf(a,b,u),lerpf(c,d,u),v)*(1-blend)-s.x*blend)*preload("res://render_scale.gd").AUTHORED_TO_WORLD

# Fixed browser-derived comparison forest; battle seed does not reroll the map.
static func place_trees(field: Dictionary,_units: Array,_seed_value: int) -> void:
	field.trees=[]
	for index in field.source_trees.size():
		var site:Dictionary=field.source_trees[index]
		var fir:bool=preload("res://treegen_forest.gd").is_fir(index) if preload("res://treegen_forest.gd").ENABLED else site.species=="fir"
		if fir:continue # Fir presentation deferred; preserve source sites/assets for later.
		var retained:Dictionary=site.duplicate(true)
		retained.treegen_index=index
		field.trees.append(retained)
	field.blocked=[]
	for tree in field.trees:
		field.blocked.append("%d,%d" % [int(tree.cell[0]),int(tree.cell[1])])

static func wear_at(x:float,z:float) -> float:
	var fx:float=(x+64)*8-0.5;var fz:float=(z+64)*8-0.5
	var ix:=int(floor(fx));var iz:=int(floor(fz));var u:=fx-ix;var v:=fz-iz
	var a:=wear[(clampi(iz,0,1023)*1024+clampi(ix,0,1023))*4]/255.0
	var b:=wear[(clampi(iz,0,1023)*1024+clampi(ix+1,0,1023))*4]/255.0
	var c:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix,0,1023))*4]/255.0
	var d:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix+1,0,1023))*4]/255.0
	return lerpf(lerpf(a,b,u),lerpf(c,d,u),v)
