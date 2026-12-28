extends RefCounted
# The Blender fit is authored in female bind space. Match the full source
# index stream before applying a mask. Never edit shared body/gear arrays.
static var masks={}
static var bind=PackedVector3Array()
static var indices=PackedInt32Array()

static func read_indices(f):
	return f.get_buffer(4*f.get_32()).to_int32_array()

static func load_fit():
	if not masks.is_empty():return
	var f=FileAccess.open("res://creator/SmockFit.bin",FileAccess.READ)
	if not f or f.get_32()!=1:
		push_error("Missing or unsupported smock fit")
		return
	var count=f.get_32()
	indices=read_indices(f)
	bind=f.get_buffer(12*count).to_vector3_array()
	for part in ["BaseTorso0","BaseLegs0","BaseLegs1","ScaleGuardLeggings0"]:
		var n=f.get_32()
		var src=read_indices(f)
		masks[part]=[n,src,read_indices(f)]
	f.close()

static func compatible(data):
	load_fit()
	return bind.size()==data[Mesh.ARRAY_VERTEX].size() and indices==data[Mesh.ARRAY_INDEX]

static func visible_faces(data,key):
	load_fit()
	var entry=masks.get(key)
	if not entry or entry[0]!=data[Mesh.ARRAY_VERTEX].size() or entry[1]!=data[Mesh.ARRAY_INDEX]:
		push_warning("Smock mask does not match "+key)
		return data
	var out=data.duplicate()
	out[Mesh.ARRAY_INDEX]=entry[2]
	return out

static func exposed_skin(c,fallback):
	var original=c.parts.BaseTorso.mesh
	var torso=c.female.surface("BaseTorso",0,original,c,false,false)[0]
	var result=visible_faces(torso,"BaseTorso0")
	if result[Mesh.ARRAY_INDEX]==torso[Mesh.ARRAY_INDEX]:return fallback
	return result
