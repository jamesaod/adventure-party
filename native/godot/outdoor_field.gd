extends RefCounted
const Contours=preload("res://terrain_contours.gd")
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
	Contours.build(sample)
	place_trees(field,[],0)
	return field
static func sample(x: float,z: float) -> Vector2:
	if x<field_bounds.x or z<field_bounds.y or x>field_bounds.x+field_bounds.z or z>field_bounds.y+field_bounds.w: return Vector2.ZERO
	var fx: float=(x-field_bounds.x)/field_bounds.z*field_size-0.5; var fz: float=(z-field_bounds.y)/field_bounds.w*field_size-0.5
	var ix:=int(floor(fx)); var iz:=int(floor(fz)); var u:=fx-ix; var v:=fz-iz
	# Both channels use the same four bilinear neighbours.
	var x0:=clampi(ix,0,field_size-1);var x1:=clampi(ix+1,0,field_size-1)
	var row0:=clampi(iz,0,field_size-1)*field_size;var row1:=clampi(iz+1,0,field_size-1)*field_size
	var i00:=(row0+x0)*4;var i10:=(row0+x1)*4
	var i01:=(row1+x0)*4;var i11:=(row1+x1)*4
	var result:=Vector2.ZERO
	for c in 2:
		var a:=values[i00+c]
		var b:=values[i10+c]
		var d:=values[i01+c]
		var e:=values[i11+c]
		result[c]=lerpf(lerpf(a,b,u),lerpf(d,e,u),v)
	return result
# Upper bound: terrain contours can rise, while stream depth and wear only lower ground.
static func maximum_elevation()->float:
	return Contours.MAX_RISE+.032+.018 if Contours.enabled else 0.0

static func elevation(x: float,z: float) -> float:
	var s:=sample(x,z)
	var blend:=maxf(smoothstep(0,0.14,s.x),smoothstep(0,0.02,s.y))
	var fx: float=(x+64)*8-0.5; var fz: float=(z+64)*8-0.5
	var ix:=int(floor(fx)); var iz:=int(floor(fz)); var u:=fx-ix; var v:=fz-iz
	var a:=wear[(clampi(iz,0,1023)*1024+clampi(ix,0,1023))*4+1]/255.0
	var b:=wear[(clampi(iz,0,1023)*1024+clampi(ix+1,0,1023))*4+1]/255.0
	var c:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix,0,1023))*4+1]/255.0
	var d:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix+1,0,1023))*4+1]/255.0
	return Contours.lift(x,z)+(-0.1524*lerpf(lerpf(a,b,u),lerpf(c,d,u),v)*(1-blend)-s.x*blend)*preload("res://render_scale.gd").AUTHORED_TO_WORLD

# Deterministic seven-preset forest, uniformly sampled across eligible interior cells.
# The original source_trees remain untouched for recovery/comparison.
# Keep the trunk/root footprint clear of water, with a three-hex setback from the map boundary.
static func dry_tree_site(x:float,z:float)->bool:
	if sample(x,z).y>0.001:return false
	for i in 16:
		var angle:float=TAU*float(i)/16.0
		if sample(x+cos(angle)*0.5,z+sin(angle)*0.5).y>0.001:return false
	return true

static func place_trees(field: Dictionary,_units: Array,_seed_value: int) -> void:
	var Rules=preload("res://movement_rules.gd")
	var depths:Dictionary={}
	var frontier:Array[Vector2i]=[]
	for cell in field.cells:
		var p:=Vector2i(int(cell[0]),int(cell[1]))
		for direction in Rules.DIRS:
			if not field.domain.has(Rules.key(p+direction)):
				depths[Rules.key(p)]=0;frontier.append(p);break
	var cursor:=0
	while cursor<frontier.size():
		var p:Vector2i=frontier[cursor];cursor+=1
		for direction in Rules.DIRS:
			var n:Vector2i=p+direction;var key:String=Rules.key(n)
			if field.domain.has(key) and not depths.has(key):
				depths[key]=int(depths[Rules.key(p)])+1;frontier.append(n)
	field.trees=[];field.blocked=[]
	var random:=RandomNumberGenerator.new();random.seed=724205
	var species_list:Array=preload("res://treegen_forest.gd").PACK_SPECIES
	for cell in field.cells:
		var p:=Vector2i(int(cell[0]),int(cell[1]));var key:String=Rules.key(p)
		var depth:int=depths[key];var world:Vector3=Rules.world(p)
		var chance:float=0.04
		var roll:=random.randf();var variant:=random.randi_range(0,4);var species_index:=random.randi_range(0,6);var yaw:=random.randf()*TAU
		if depth<3 or roll>=chance or not dry_tree_site(world.x,world.z):continue
		if depth>=2:
			var protected:=false
			# Preserve both deployment areas, independent of encounter seed/roster.
			for anchor in [Vector2i(-8,0),Vector2i(8,0),Vector2i(2,0)]:
				if Rules.distance(p,anchor)<5:protected=true;break
			if protected:continue
		var species:String=species_list[species_index]
		field.trees.append({"cell":[p.x,p.y],"x":world.x,"z":world.z,"species":species,"pack_species":species,"pack_variant":variant,"treegen_index":variant,"yaw":yaw,"border_depth":depth})
		field.blocked.append(key)
	field.tree_evaluation={"boundary_rows":3,"distribution":"uniform-interior","density":0.04,"trees":field.trees.size(),"seed":724205}

static func wear_at(x:float,z:float) -> float:
	var fx:float=(x+64)*8-0.5;var fz:float=(z+64)*8-0.5
	var ix:=int(floor(fx));var iz:=int(floor(fz));var u:=fx-ix;var v:=fz-iz
	var a:=wear[(clampi(iz,0,1023)*1024+clampi(ix,0,1023))*4]/255.0
	var b:=wear[(clampi(iz,0,1023)*1024+clampi(ix+1,0,1023))*4]/255.0
	var c:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix,0,1023))*4]/255.0
	var d:=wear[(clampi(iz+1,0,1023)*1024+clampi(ix+1,0,1023))*4]/255.0
	return lerpf(lerpf(a,b,u),lerpf(c,d,u),v)
