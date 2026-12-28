extends "res://creator/body_fit.gd"
# Honey's fitted deformation fields in creator bind metres. Keep percentages in
# profiles. Interpolate deltas from the immutable rest mesh on every edit.
const REVISION="FemaleBody-1.0 · 2026-12-27"
const GROUPS={
	"PROPORTIONS":["Overall Height","Leg Length","Torso Length","Hip Length"],
	"CHEST":["Bust","Bust Width","Breast Lift","Rib Cage Width"],
	"ARMS & HANDS":["Shoulder Width","Upper Arm Thickness","Forearm Thickness","Wrist Thickness","Hand Size"],
	"WAIST & HIPS":["Waist Width","Abdomen Scale","Hip Width","Glute Scale","Glute Height"],
	"LEGS & FEET":["Thigh Width","Calf Size","Ankle Thickness","Foot Size"]
}
const POSITIVE=["Bust Width","Abdomen Scale","Glute Scale","Glute Height"]
const PARTS=["BaseTorso","BaseLegs","Hands","Feet"]
const SCALE=1.84896/1.6256
var surfaces={}
var fields={}
var rest:PackedVector3Array
var offsets:PackedVector3Array
var grid_offsets:PackedVector3Array
var chest_ids:=PackedInt32Array()
var width_table:PackedFloat32Array
var grid:PackedInt32Array
var steps:int
var last={}
var controls={}
var stature
var page
var mesh_cache={}
func rest_vertices(key,s):
	var ids:PackedInt32Array=surfaces[key][s][0]
	var v=PackedVector3Array()
	v.resize(ids.size())
	for i in ids.size():v[i]=rest[ids[i]]
	return v

static func migrate(old):
	var z={"morph_version":1,"preset":clampi(int(old.get("preset",-1)),-1,7)}
	if old.get("morph_version",0)==1:
		for keys in GROUPS.values():
			for key in keys:z[key]=clampi(int(old.get(key,0)),0 if key in POSITIVE else -100,100)
		return z
	# Translate legacy body composition sliders once, before discarding them.
	var fat=float(old.get("Fullness",0))
	var mass=float(old.get("Muscularity",0))
	var frame=float(old.get("Frame",0))
	var hip=float(old.get("Hips",0))
	var arm=float(old.get("Upper arms",0))
	var linked=1. if old.get("linked",true) else 0.
	var leg=float(old.get("Leg length",0))
	var bust=float(old.get("Bust",old.get("Chest",0)))+.23*fat
	z.merge({
		"Overall Height":(float(old.get("height_in",64))-64.)*100./6.4,
		"Leg Length":leg*.57,"Torso Length":-leg*.93,
		"Shoulder Width":old.get("Shoulders",0)+.52*frame+.14*mass,
		"Rib Cage Width":(old.get("Chest",0) if old.has("Bust") else 0)+.38*frame+.42*mass+.25*fat,
		"Upper Arm Thickness":arm+.56*mass+.42*fat,
		"Forearm Thickness":old.get("Forearms",0)+.28*linked*arm+.25*frame+.56*mass+.17*fat,
		"Waist Width":old.get("Waist",0)+.17*frame+.86*fat,
		"Hip Width":hip+.30*frame+.39*fat,
		"Glute Scale":old.get("Seat",0)+.32*linked*hip+.37*mass+.46*fat,
		"Thigh Width":old.get("Thighs",0)+.28*linked*hip+.36*mass+.55*fat,
		"Calf Size":old.get("Calves",0)+.22*linked*old.get("Thighs",0)+.39*mass+.22*fat,
		"Abdomen Scale":.55*fat,"Bust":maxf(0.,bust),"Bust Width":bust})
	for key in z:z[key]=roundi(z[key])
	return migrate(z)

func setup(c,parent):
	page=c.add(parent,VBoxContainer.new())
	for group in GROUPS:
		c.heading(page,group)
		for key in GROUPS[group]:
			var row=c.add(page,HBoxContainer.new())
			var label=c.caption(row,key)
			label.size_flags_horizontal=Control.SIZE_FILL
			label.custom_minimum_size.x=161
			label.add_theme_font_size_override("font_size",14)
			var slider=c.add(row,HSlider.new(),true)
			slider.min_value=0 if key in POSITIVE else -100
			slider.max_value=100
			slider.step=1
			slider.tick_count=3
			slider.ticks_on_borders=true
			slider.custom_minimum_size=Vector2(82,31)
			slider.tooltip_text=key+"   "+str(int(slider.min_value))+"% to 100%"
			if key=="Overall Height":slider.tooltip_text="Scale the complete figure from 90% to 110%"
			if key in ["Leg Length","Torso Length"]:slider.tooltip_text="Changes stature independently of Overall Height"
			var value=c.caption(row,"0%",true)
			value.size_flags_horizontal=Control.SIZE_FILL
			value.custom_minimum_size.x=55
			value.add_theme_font_size_override("font_size",14)
			value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			controls[key]=[slider,value]
			slider.value_changed.connect(c.change_zone.bind(key))
			c.action(row,"↺",c.change_zone.bind(0,key)).tooltip_text="Reset "+key
			if key=="Hip Length":
				stature=c.caption(page,"",true)
				stature.tooltip_text=REVISION
func show_value(key,value):
	controls[key][0].set_value_no_signal(value)
	controls[key][1].text=("%+d%%"%int(value)) if value else "0%"

func load_data():
	if fields:return
	var f=FileAccess.open("res://creator/FemaleBody.bin",FileAccess.READ)
	var magic=f.get_buffer(f.get_32()).get_string_from_utf8()
	assert(magic=="HoneyBody1")
	rest=f.get_buffer(f.get_32()*12).to_vector3_array()
	for i in rest.size():
		var p=rest[i]
		if p.y>=1.22 and p.y<=1.50 and p.z>=.012 and absf(p.x)<=.188:chest_ids.append(i)
	for part in PARTS:
		var key=f.get_buffer(f.get_32()).get_string_from_utf8()
		assert(part==key)
		surfaces[key]=[]
		for surface in f.get_32():
			var count=f.get_32()
			var ids=f.get_buffer(count*4).to_int32_array()
			var triangles=f.get_buffer(f.get_32()*4).to_int32_array()
			var joints=f.get_buffer(count*16).to_int32_array()
			var weights=f.get_buffer(count*16).to_float32_array()
			var motion=[]
			for j in f.get_32():motion.append(f.get_buffer(count*12).to_vector3_array())
			surfaces[key].append([ids,triangles,joints,weights,motion])
	steps=f.get_32()
	width_table=f.get_buffer(301*101*4).to_float32_array()
	for j in f.get_32():
		var name=f.get_buffer(f.get_32()).get_string_from_utf8()
		var count=f.get_32()
		fields[name]=[f.get_buffer(count*4).to_int32_array(),f.get_buffer(count*12).to_vector3_array()]
	grid=f.get_buffer(30*74*81*4).to_int32_array()
	assert(f.get_position()==f.get_length())
func accumulate(key:String,gain:float):
	if absf(gain)<.0000001:return
	var ids:PackedInt32Array=fields[key][0]
	var d:PackedVector3Array=fields[key][1]
	for j in ids.size():offsets[ids[j]]+=d[j]*gain
func anchors(key:String,v:float,mid:int):
	var u=mid+v*(4-mid)
	for j in 5:
		if j!=mid:accumulate(key+str(j),maxf(0.,1.-absf(u-j)))
func morph_ease(u:float)->float:
	u=clampf(u,0.,1.)
	return u*u*u*(10.+u*(-15.+6.*u))
var flatten:=0.
var spread:=0.
var chest_changed:=false
func chest(bust:int,width:int,lift:int):
	flatten=maxf(0.,-bust*.01)
	bust=maxi(0,bust)
	var b=bust*.015
	var h=lift*.02*(1.-flatten)
	var high=clampf(2.*b-2.,0.,1.)
	var sizes=[maxf(0.,1.-b),b-1.5*high,high]
	var mid=clampf(h,-1.,1.)*(1.-maxf(0.,absf(h)-1.))
	accumulate("b4",sizes[1]*maxf(0.,1.-absf(h)))
	accumulate("b6",high*maxf(0.,1.-absf(h)))
	var strengths=[-mid,mid,-h-1.,h-1.]
	for j in 4:
		for i in 3:accumulate("b"+str(7+3*j+i),sizes[i]*maxf(0.,strengths[j]))
	# The old lateral-only field pushed the outer edge by up to 51 mm.
	# Keep the calibrated inward fit, but distribute expansion around the curve.
	var amp=width_table[bust*303+width]
	accumulate("w0",maxf(0.,-amp/16.))
	spread=.023*amp/(amp+22.) if amp>0. else 0.
	spread*=1.-flatten
	chest_changed=bust>0 or flatten>0. or width>0 or lift!=0

# Sample the same continuous field for the jersey, skin and outer layers.
# The centre-front relief tapers out before the sleeve and lower ribs.
func chest_delta(p:Vector3)->Vector3:
	if p.y<1.22 or p.y>1.50 or p.z<.012 or absf(p.x)>.188:return Vector3.ZERO
	var x=absf(p.x)
	var t=(p.y-1.36)/.14
	var arc=pow(1.-t*t,2.)
	var front=smoothstep(.012,.102,p.z)
	var d=Vector3.ZERO
	if spread>0.:
		var side=sin(minf(1.,x/.22)*PI*.84)*(1.-smoothstep(.135,.188,x))
		d.x=signf(p.x)*spread*arc*front*side
		d.z=spread*.36*arc*front*smoothstep(0.,.10,x)*(1.-smoothstep(.10,.176,x))
	if flatten>0.:
		var depth=.058*flatten*arc*(1.-smoothstep(.086,.182,x))
		d.z-=depth*smoothstep(.01,.134,p.z)
	return d
# Transform the original smooth normals with the fitted surface. Rebuilding
# faces directly would turn every split UV corner of the dress into a crease.
func fit_bodice_normals(data:Array,bind:PackedVector3Array):
	var ns:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	const R=.029
	var gradients={}
	for i in bind.size():
		var p=bind[i]
		if p.y<1.205 or p.y>1.51 or absf(p.x)>.205 or p.z<.012:continue
		if not gradients.has(p):
			var dx=garment(p+Vector3.RIGHT*R)-garment(p-Vector3.RIGHT*R)
			var dy=garment(p+Vector3.UP*R)-garment(p-Vector3.UP*R)
			var dz=garment(p+Vector3.BACK*R)-garment(p-Vector3.BACK*R)
			var basis=Basis(dx,dy,dz).scaled(Vector3.ONE/(2.*R))
			gradients[p]=basis.inverse().transposed() if basis.determinant()>.1 else Basis.IDENTITY
		ns[i]=(gradients[p]*ns[i]).normalized()
	data[Mesh.ARRAY_NORMAL]=ns

func evaluate(z):
	load_data()
	if offsets.size() and last==z:return
	last=z.duplicate()
	offsets.clear()
	offsets.resize(rest.size())
	var v={}
	for key in controls:v[key]=.01*z.get(key,0)
	for pair in [["hip","Hip Width"],["thigh","Thigh Width"],["rib","Rib Cage Width"],["arm","Upper Arm Thickness"],["shoulder","Shoulder Width"]]:
		anchors(pair[0],v[pair[1]],2)
	for pair in [["glute","Glute Scale"],["rise","Glute Height"],["belly","Abdomen Scale"]]:
		anchors(pair[0],v[pair[1]],0)
	accumulate("thighGain",pow(maxf(0.,-v["Hip Width"]),1.22)*maxf(0.,v["Thigh Width"]))
	var waist=v["Waist Width"]
	accumulate("waist",waist*(1.-.28*v["Abdomen Scale"]*maxf(waist,0.)))
	accumulate("soft",morph_ease((-waist-.5)*2.))
	chest(z.get("Bust",0),z.get("Bust Width",0),z.get("Breast Lift",0))
	var fore=v["Forearm Thickness"]
	var roundness=morph_ease(fore/.82)
	accumulate("forelin",fore-roundness)
	accumulate("forecurve",fore*fore-roundness)
	accumulate("fore",roundness)
	accumulate("wrist",v["Wrist Thickness"])
	accumulate("hand",v["Hand Size"])
	accumulate("ankle",v["Ankle Thickness"])
	accumulate("calf",v["Calf Size"])
	accumulate("calfArc",smoothstep(0.,1.,v["Calf Size"]))
	var foot=v["Foot Size"]
	accumulate("foot",.75*foot+.375*foot*foot-.125*pow(foot,4.))
	accumulate("leg",v["Leg Length"])
	accumulate("torso",v["Torso Length"])
	accumulate("length",v["Hip Length"])
	# Preserve the complete body offset array for fitting and collision.
	# Equipment evaluates the continuous component at its own vertices.
	grid_offsets=offsets.duplicate()
	if spread>0. or flatten>0.:
		for i in chest_ids:offsets[i]+=chest_delta(rest[i])

# Interpolate the body displacement in a fixed bind-space lattice for equipment.
func lattice(p:Vector3)->Vector3:
	var r=(p*40.+Vector3(40.,0.,13.)).clamp(Vector3.ZERO,Vector3(79.999,72.999,28.999))
	var i=int(r.x)+81*int(r.y)+5994*int(r.z)
	var t=r-r.floor()
	var a=grid_offsets[grid[i]].lerp(grid_offsets[grid[i+1]],t.x)
	var b=grid_offsets[grid[i+81]].lerp(grid_offsets[grid[i+82]],t.x)
	i+=5994
	var d=grid_offsets[grid[i]].lerp(grid_offsets[grid[i+1]],t.x)
	var e=grid_offsets[grid[i+81]].lerp(grid_offsets[grid[i+82]],t.x)
	return a.lerp(b,t.y).lerp(d.lerp(e,t.y),t.z)

func garment(p:Vector3)->Vector3:
	var delta=lattice(p)
	if not chest_changed or p.y<1.20 or p.y>1.52 or p.z<.01 or absf(p.x)>.21:return p+delta
	# Blend adjacent samples over one grid cell where a layer spans the bust.
	# The continuous width and depth remain independent of grid resolution.
	var blend=smoothstep(.04,.125,p.z)*smoothstep(1.20,1.29,p.y)*(1.-smoothstep(1.4,1.52,p.y))
	blend*=1.-smoothstep(.15,.21,absf(p.x))
	if blend>0.:
		const X=Vector3(.023,0,0)
		const Y=Vector3(0,.023,0)
		var adjacent=lattice(p-X)+lattice(p+X)+lattice(p-Y)+lattice(p+Y)
		delta=delta.lerp(adjacent*.25,.66*blend)
	return p+delta+chest_delta(p)

# Weight each triangle by its angle at the vertex. This prevents the narrow
# edge splits on the limbs from dominating the light across a smooth curve.
func surface(key,s,original,c,base_fit,tucked):
	var info=surfaces[key][s]
	var ids:PackedInt32Array=info[0]
	var p=PackedVector3Array()
	p.resize(ids.size())
	for i in ids.size():p[i]=rest[ids[i]]+offsets[ids[i]]
	var cache_key=key+str(s)
	var old=mesh_cache.get(cache_key)
	if old and old[0]==p and old[1]==base_fit and old[2]==tucked:return old[3]
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=p
	data[Mesh.ARRAY_BONES]=info[2]
	data[Mesh.ARRAY_WEIGHTS]=info[3]
	data[Mesh.ARRAY_INDEX]=info[1]
	var calf=s==0 and key in ["Feet","BaseLegs"]
	var jersey=s==1 and key in ["BaseTorso","BaseLegs"]
	var ns=normals(p,info[1],calf,jersey)
	data[Mesh.ARRAY_NORMAL]=ns
	if key=="BaseTorso":
		if base_fit and s==1:
			data[Mesh.ARRAY_VERTEX]=rest_vertices(key,s)
			c.base_under_armor(data)
			data[Mesh.ARRAY_VERTEX]=p
		if s==0:
			var colors=PackedColorArray()
			colors.resize(ids.size())
			for i in ids.size():
				var r=rest[ids[i]]
				var shadow=.9*(1.-flatten)*smoothstep(.058,.115,r.z)*exp(-pow(r.x/.011,2.)-pow((r.y-1.391)/.026,2.))
				colors[i]=Color.WHITE.lerp(Color(.52,.34,.28),shadow)
			data[Mesh.ARRAY_COLOR]=colors
	if tucked and s==1:
		var show=PackedInt32Array()
		var tris:PackedInt32Array=info[1]
		for i in range(0,tris.size(),3):
			if minf(rest[ids[tris[i]]].y,minf(rest[ids[tris[i+1]]].y,rest[ids[tris[i+2]]].y))<.995:
				show.append(tris[i])
				show.append(tris[i+1])
				show.append(tris[i+2])
		data[Mesh.ARRAY_INDEX]=show
	var shapes:Array[Array]=[]
	for movement in info[4]:
		var shape=[]
		shape.resize(Mesh.ARRAY_MAX)
		var target=p.duplicate()
		for j in ids.size():target[j]+=movement[j]
		var n=normals(target,info[1],calf,jersey)
		if original.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE:
			target=movement
			for j in ids.size():n[j]-=ns[j]
		shape[Mesh.ARRAY_VERTEX]=target
		shape[Mesh.ARRAY_NORMAL]=n
		shapes.append(shape)
	mesh_cache[cache_key]=[p,base_fit,tucked,[data,shapes]]
	return [data,shapes]

# Move joint pivots with the fitted mesh. Supply the matching inverse bind
# offsets so the mesh receives each length or shoulder change exactly once.
func sync_rig(modifier,z):
	var sk=modifier.get_skeleton()
	var leg=z.get("Leg Length",0)*.00072*SCALE
	var torso=z.get("Torso Length",0)*.00044*SCALE
	var hip=z.get("Hip Length",0)*.01
	var shoulder=z.get("Shoulder Width",0)*.00026*SCALE
	modifier.adjustments=[]
	bind_deltas.clear()
	if not (leg or torso or hip or shoulder):return
	var shifts=[]
	shifts.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		var name=String(sk.get_bone_name(i))
		var rest_pos=sk.get_bone_global_rest(i).origin
		var side=signf(rest_pos.x)
		var y=-rest_pos.z*.01
		var h=(y-.002)/SCALE
		var parent=sk.get_bone_parent(i)
		var parent_shift=shifts[parent] if parent>=0 else Vector3.ZERO
		var diff:Vector3=parent_shift
		if name=="Hips" or name.begins_with("Spine_") or name=="Neck" or name.begins_with("UpperLeg") or name.begins_with("LowerLeg") or name.begins_with("Ankle"):
			var length=leg
			if name.begins_with("LowerLeg"):length=leg*.5
			if name.begins_with("Ankle"):length=0.
			var pelvis=-.020074*h if h<.7464 else (-.015+.09214*(h-.7464) if h<1.03654 else .020074*(1.62153-h))
			var shift=length+torso*clampf((h-.88)/.32,0.,1.)+hip*SCALE*pelvis
			diff=Vector3(0,0,-100.*shift)
		elif name.begins_with("Shoulder_"):diff+=Vector3.RIGHT*side*shoulder*100.
		shifts[i]=diff
		bind_deltas[name]=Vector3(diff.x,-diff.z,diff.y)*.01
		if diff!=parent_shift and parent>=0:
			modifier.adjustments.append([i,sk.get_bone_global_rest(parent).basis.inverse()*(diff-parent_shift)])
