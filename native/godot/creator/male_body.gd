extends "res://creator/body_fit.gd"
# Bind metres, HD Neutral M calibration. Mesh and joint changes were measured
# separately. Use the game's limb axes and cap the extreme CC bone scaling.
const GROUPS={
	"BUILD":["Frame","Muscularity","Fullness"],
	"PROPORTIONS":["Leg length","Torso Length","Hip Length","Arm length"],
	"CHEST & SHOULDERS":["Shoulders","Neck","Chest","Chest Depth","Pectoral Size","Pectoral Height","Deltoid Depth"],
	"ARMS & HANDS":["Upper arms","Forearms","Wrist Thickness","Hand Size"],
	"WAIST & HIPS":["Waist","Abdomen Depth","Hips","Seat","Glute Height"],
	"LEGS & FEET":["Thighs","Calves","Ankle Thickness","Foot Size"]
}
# Keep the original saved keys. New controls default to zero.
const LABELS={"Leg length":"Leg Length","Arm length":"Arm Length","Shoulders":"Shoulder Width","Neck":"Neck Thickness","Chest":"Chest Width","Upper arms":"Upper Arm Thickness","Forearms":"Forearm Thickness","Waist":"Waist Width","Hips":"Hip Width","Seat":"Glute Scale","Thighs":"Thigh Width","Calves":"Calf Size"}
const PARTS=["BaseTorso","BaseLegs","Hands","Feet"]
const CURRENT_VERSION=2
const LEG=.078
const TORSO=.048
const REACH=.041
var stature
var surfaces={}
var leg:float
var torso:float
var hip:float
var shoulder:float
var reach:float
var pelvis:float
var hand:float
var foot:float

static func length_delta(z)->float:
	return .01*(LEG*z.get("Leg length",0)+TORSO*z.get("Torso Length",0))

# Older characters used "Leg length" for a balance control at fixed stature.
static func migrate(old):
	var z={"male_version":clampi(int(old.get("male_version",1)),1,CURRENT_VERSION),"height_in":snappedf(clampf(float(old.get("height_in",69.5)),54,78),.5),
		"linked":old.get("linked",true)==true,"preset":clampi(int(old.get("preset",-1)),-1,7)}
	for keys in GROUPS.values():
		for k in keys:z[k]=clampi(int(old.get(k,0)),-100,100)
	if int(old.get("male_version",0))<1:
		z["Torso Length"]=-roundi(.96*z["Leg length"])
		z["Leg length"]=roundi(.96*TORSO/LEG*z["Leg length"])
		z["Chest Depth"]=roundi(.72*z.Chest)
	return z

static func peak(a:float,lo:float,mid:float,hi:float)->float:
	return smoothstep(lo,mid,a)*(1.-smoothstep(mid,hi,a))

# Positive hip length redistributes height across the whole figure with
# a fixed sole and crown. Independent spine and leg controls add stature.
func lift(h:float)->float:
	var rise=leg*clampf((h-.056)/.846,0.,1.)+torso*smoothstep(.915,1.408,h)
	return rise+hip*(.035*smoothstep(.754,1.067,h)-.035*clampf((h-.001)/1.831,0.,1.))

func sync_rig(modifier,v:PackedFloat32Array):
	leg=LEG*v[11]
	torso=TORSO*v[16]
	hip=v[17]
	shoulder=.026*v[0]+.010*v[1]
	reach=REACH*v[12]
	pelvis=.009*v[4]+.004*v[8]
	hand=.155*v[23]
	foot=.106*v[27]
	var sk=modifier.get_skeleton()
	bind_deltas.clear()
	if not (leg or torso or hip or shoulder or reach or pelvis or hand or foot):return
	var shifts=[]
	for i in sk.get_bone_count():
		var bone=String(sk.get_bone_name(i))
		var pos=sk.get_bone_global_rest(i).origin*.01
		var side=signf(pos.x)
		var parent=sk.get_bone_parent(i)
		var prior:Vector3=shifts[parent] if parent>=0 else Vector3.ZERO
		var diff=prior
		if bone=="Hips" or bone.begins_with("Spine_") or bone in ["Neck","Head"]:
			diff.z=-lift(-pos.z)
		elif bone.begins_with("UpperLeg") or bone.begins_with("LowerLeg") or bone.begins_with("Ankle"):
			diff=Vector3(side*pelvis*smoothstep(.42,.90,-pos.z),0,-lift(-pos.z))
		elif bone.begins_with("Ball") or bone.begins_with("Toes"):
			diff.y=foot*(pos.y+.037)
		elif bone.begins_with("Shoulder_"):
			diff.x=side*shoulder
		elif bone.begins_with("Elbow_"):
			diff.x=side*(shoulder+.55*reach)
		elif bone.begins_with("Hand_"):
			diff.x=side*(shoulder+reach)
		elif bone.begins_with("Thumb") or bone.begins_with("IndexFinger"):
			diff.x=side*(shoulder+reach+hand*(absf(pos.x)-.800))
		shifts.append(diff)
		bind_deltas[bone]=Vector3(diff.x,-diff.z,diff.y)
		if parent>=0 and diff!=prior:
			modifier.adjustments.append([i,sk.get_bone_global_rest(parent).basis.inverse()*((diff-prior)*100.)])

# Apply the same continuous field to skin, jersey and layered equipment.
# v indexes follow creator.ZONE_NAMES. All evaluation starts at rest.
func point(p:Vector3,v:PackedFloat32Array,definition:float)->Vector3:
	var x=absf(p.x)
	var h=p.y
	var z=p.z
	var side=signf(p.x)
	var q=p
	var mass=v[9]*definition*(1.-.42*maxf(0.,v[10]))
	var fat=v[10]
	var frame=v[7]
	var arm=smoothstep(.17,.269,x)*smoothstep(1.18,1.35,h)
	q.y+=lerpf(lift(h),lift(1.44),arm)
	if h>1.14:
		var cap=peak(x,.142,.235,.342)*peak(h,1.285,1.435,1.585)
		var upper=peak(x,.21,.36,.521)
		var fore=peak(x,.495,.596,.758)
		var wrist=peak(x,.621,.761,.846)
		var palm=smoothstep(.748,.824,x)
		var dy=h-1.432
		var dz=z+.036
		var size=arm*(upper*(.215*v[2]+.054*mass)+fore*(.189*v[14]+.04*mass)+.168*wrist*v[22]+hand*palm+.105*frame*(1.-palm))
		q.y+=dy*size+cap*mass*(.14*dy+.009)
		q.z+=dz*size+cap*(z+.059)*(.11*mass+.19*v[21])
		var joint=smoothstep(.059,.222,x)*smoothstep(1.19,1.422,h)*(1.-smoothstep(1.508,1.60,h))
		q.x+=side*(shoulder*lerpf(joint,1.,arm)+arm*(reach*clampf((x-.191)/.609,0.,1.)+hand*palm*(x-.800)))
		var trap=peak(x,.031,.096,.205)*peak(h,1.387,1.496,1.571)
		q.y+=.018*mass*trap
		var chest=peak(h,1.12,1.325,1.52)*(1.-smoothstep(.135,.268,x))
		var lat=peak(h,1.10,1.305,1.459)*peak(x,.048,.151,.217)
		q.x+=p.x*.095*chest*v[1]+side*.012*lat*mass
		q.z+=(z+.012)*.177*chest*v[18]-.014*mass*(trap+lat)*smoothstep(.012,.113,-z)
		var pec=peak(x,.002,.092,.202)*smoothstep(.005,.087,z)
		var bulk=clampf((.021 if v[19]>0. else .011)*v[19]+.012*mass,-.014,.029)
		# Move both the upper and lower pectoral contours. Broaden the
		# transition at the sternum and fade before the arm socket.
		q.z+=bulk*pec*peak(h,1.203,1.35,1.488)
		q.y+=.015*v[20]*pec*peak(h,1.166,1.343,1.513)
		var neck=smoothstep(1.44,1.522,h)*(1.-smoothstep(1.546,1.596,h))*(1.-smoothstep(.067,.115,x))
		q.x+=p.x*.12*v[13]*neck
		q.z+=(z+.016)*.115*v[13]*neck
	var core=1.-smoothstep(.182,.282,x)
	var body=smoothstep(.649,.905,h)*(1.-smoothstep(1.375,1.52,h))*core
	q.x+=p.x*.11*frame*body
	q.z+=(z+.016)*.126*frame*body
	var waist=peak(h,.881,1.114,1.338)*core
	var width=minf(v[3],1.)
	q.x+=p.x*.175*width*waist
	q.z+=(z+.012)*.052*width*waist
	var abdomen=peak(h,.82,1.066,1.304)*(1.-smoothstep(.051,.197,x))*smoothstep(.003,.092,z)
	q.z+=abdomen*(.034*v[24]+.042*fat-.007*mass)
	if h<1.17:
		var hips=peak(h,.595,.891,1.166)
		var rear=smoothstep(.005,.126,-z)*peak(x,-.055,.088,.225)
		q.x+=p.x*.155*hips*v[4]+side*.004*v[15]*rear*hips
		q.z-=rear*peak(h,.671,.888,1.076)*(.037*v[15]+.012*fat+.009*mass)
		q.y+=rear*peak(h,.651,.878,1.089)*.031*v[25]
		if h<.97:
			var axis=x-lerpf(.114,.096,smoothstep(.49,.91,h))
			var thigh=peak(h,.476,.677,.945)
			var calf=peak(h,.098,.335,.506)
			var ankle=peak(h,.042,.135,.272)
			var thick=thigh*(.185*v[5]+.039*mass)+calf*(.181*v[6]+.038*mass)+ankle*.172*v[26]+.104*frame*peak(h,.13,.468,.916)
			var toe=1.-smoothstep(.061,.148,h)
			var center=lerpf(.021,.002,smoothstep(.30,.69,h))
			q.x+=side*axis*(thick+.80*toe*foot)*smoothstep(.005,.073,x)
			q.z+=(z+center)*thick+toe*foot*(z+.037)
			q.y+=(h-.001015)*toe*foot*.48
	# Once width saturates, distribute further volume around the lower
	# trunk. Use bind coordinates for the falloff across garment seams.
	if v[3]>1. and h<1.375:
		var extra=(v[3]-1.)*core
		var volume=extra*peak(h,.841,1.105,1.346)
		q.x+=q.x*.162*volume
		q.z+=(q.z*.11-.017)*volume
		q.z+=.021*extra*peak(h,1.06,1.207,1.375)*smoothstep(0.,.092,z)
	return q

# Limit rebuilds to parts affected by the effective controls (after linking).
const ACTIVE={
	"BaseTorso":[0,1,2,3,4,7,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25],
	"Hands":[0,1,7,9,11,12,14,16,17,22,23],
	"BaseLegs":[3,4,5,6,7,8,9,10,11,15,16,17,24,25],
	"Feet":[6,7,9,11,17,26,27],
	"PortraitNeck":[13]
}
func signature(id:String,v:PackedFloat32Array)->PackedFloat32Array:
	if not ACTIVE.has(id):return v
	var part=PackedFloat32Array()
	for i in ACTIVE[id]:part.append(v[i])
	return part
# HD Neutral M sections normalized to a 1.832 m bind height. Fit widths
# around the game limb centres, without moving a socket or changing pose.
func sculpt(p:Vector3)->Vector3:
	var x=absf(p.x)
	var h=p.y
	var z=p.z
	var q=p
	if h>1.01:
		var core=1.-smoothstep(.146,.221,x)
		var front=smoothstep(-.013,.065,z)
		var back=smoothstep(.005,.085,-z)
		var waist=peak(h,.975,1.137,1.292)
		var rib=peak(h,1.154,1.295,1.373)
		q.x-=p.x*(.035*waist+.052*rib)*core
		q.z+=core*(back*(.012*waist-.004*rib)-front*(.005*waist+.004*rib))
		var chest=peak(h,1.275,1.365,1.496)
		var pec=peak(x,.002,.083,.187)
		q.z-=front*(pec*.017*chest+core*.008*peak(h,1.383,1.459,1.52))
		q.z-=.004*front*peak(h,1.278,1.309,1.343)*pec
		q.z+=.003*peak(x,.014,.064,.148)*peak(h,1.371,1.410,1.464)*front
		var clavicle=1.453+.019*smoothstep(.02,.145,x)
		q.z+=front*.004*peak(h,clavicle-.024,clavicle,clavicle+.023)*peak(x,.006,.088,.17)
		var blade=peak(h,1.259,1.416,1.535)*back
		q.z+=blade*(.006*(1.-smoothstep(0.,.048,x))-.004*pec)
		var arm=smoothstep(.188,.299,x)*(1.-smoothstep(.643,.759,x))
		var upper=peak(x,.207,.358,.506)
		var fore=peak(x,.508,.59,.715)
		var cap=peak(x,.065,.182,.323)
		q.y+=.010*cap*smoothstep(1.455,1.528,h)
		q.y-=(h-1.435)*(.096*arm+.085*upper+.047*fore)
		q.z-=(z+.043)*(.108*arm+.102*upper+.056*fore)
		q.z-=.008*arm
		q.y+=.005*peak(x,.317,.421,.494)*smoothstep(1.402,1.468,h)
	if h<1.084:
		var axis=x-lerpf(.114,.098,smoothstep(.495,.903,h))
		var shin=peak(h,.108,.318,.512)
		var quad=peak(h,.495,.678,.814)
		q.z-=(z+.023)*(.063*shin+.054*quad)
		q.x+=signf(p.x)*axis*(.045*shin-.053*quad)*smoothstep(.009,.054,x)
		q.z+=.004*peak(h,.418,.507,.574)*smoothstep(.005,.052,z)
		q.z+=.004*peak(h,.11,.156,.228)*smoothstep(.02,.062,-z)
		q.x-=p.x*.026*peak(h,.92,1.025,1.084)
	return q

# Subtle contact colour on the skin only. The dye and skin grain remain
# live, and the directional highlights still follow the moving surface.
func shade(p:Vector3)->Color:
	var h=p.y
	var x=absf(p.x)
	var front=smoothstep(.003,.073,p.z)
	var back=smoothstep(.025,.114,-p.z)
	var shadow=0.
	var warm=0.
	if h>1.03:
		var crease=1.303+.027*smoothstep(.092,.178,x)
		var sternum=1.-smoothstep(.0,.034,x)
		var under=peak(h,crease-.046,crease,crease+.037)*peak(x,.003,.092,.181)
		var pec=peak(h,1.308,1.395,1.492)
		shadow+=front*(.18*under+.11*sternum*pec)
		shadow+=.115*peak(x,.119,.18,.257)*peak(h,1.246,1.356,1.422)
		shadow+=.075*front*peak(h,1.444,1.479,1.51)*peak(x,0.,.078,.153)
		shadow+=.114*back*sternum*peak(h,1.06,1.372,1.506)
		shadow+=.074*back*peak(x,.02,.098,.154)*peak(h,1.159,1.289,1.371)
		shadow+=.084*front*peak(h,1.063,1.167,1.296)*(sternum+peak(x,.051,.089,.131))
		shadow+=.05*peak(x,.461,.51,.561)*smoothstep(1.395,1.484,h)
		warm=peak(x,.125,.213,.304)+peak(x,.444,.506,.577)
	elif h<.82:
		var knee=peak(h,.412,.492,.556)
		warm=knee+.65*peak(h,.034,.082,.183)
		shadow+=.100*back*knee+.073*front*peak(h,.406,.451,.482)
		shadow+=.098*(1.-smoothstep(.01,.102,x))*smoothstep(.501,.757,h)
		shadow+=.043*peak(h,.111,.25,.354)*peak(x,.103,.133,.162)
	return Color(1.-shadow*.83,1.-shadow-.036*warm,1.-shadow-.041*warm)

# Relax cut edges along the visible muscles, with the open rims fixed.
func refine(rest:PackedVector3Array,tris:PackedInt32Array)->PackedVector3Array:
	var rings=PackedVector3Array()
	var count=PackedInt32Array()
	rings.resize(rest.size())
	count.resize(rest.size())
	for j in range(0,tris.size(),3):
		for k in 3:
			var i=tris[j+k]
			rings[i]+=rest[tris[j+(k+1)%3]]
			count[i]+=1
	var fitted=rest.duplicate()
	for i in rest.size():
		var p=rest[i]
		var h=p.y
		var x=absf(p.x)
		var relax=0.
		if h>1.07:
			relax=.42*smoothstep(1.084,1.235,h)*(1.-smoothstep(1.494,1.547,h))*(1.-smoothstep(.675,.748,x))
		elif h<.80:
			relax=.32*peak(h,.366,.548,.759)+.29*peak(h,.112,.227,.286)
		if count[i]:fitted[i]=sculpt(p.lerp(rings[i]/float(count[i]),relax))
	return fitted

# One curved midpoint per edge. The male base has split vertices for
# flat shading, no UVs, and normalized elbow/knee correction targets.
# Merge by rest position only on these five known skin/jersey surfaces.
func prepare(original,s):
	var src=original.surface_get_arrays(s)
	var verts:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var lookup={}
	var ids=PackedInt32Array()
	var rest=PackedVector3Array()
	var bones=PackedInt32Array()
	var weights=PackedFloat32Array()
	var moves=[]
	var shapes=original.surface_get_blend_shape_arrays(s)
	for shape in shapes:moves.append(PackedVector3Array())
	for i in verts.size():
		var p=verts[i]
		if not lookup.has(p):
			lookup[p]=rest.size()
			rest.append(p)
			for k in shapes.size():moves[k].append(shapes[k][Mesh.ARRAY_VERTEX][i]-p)
			for j in 4:
				bones.append(src[Mesh.ARRAY_BONES][4*i+j])
				weights.append(src[Mesh.ARRAY_WEIGHTS][4*i+j])
		ids.append(lookup[p])
	var indices=PackedInt32Array()
	for i in src[Mesh.ARRAY_INDEX]:indices.append(ids[i])
	var ns=PackedVector3Array()
	ns.resize(rest.size())
	for i in ids.size():ns[ids[i]]+=src[Mesh.ARRAY_NORMAL][i]
	for i in ns.size():ns[i]=ns[i].normalized()
	var edges={}
	var tris=PackedInt32Array()
	for i in range(0,indices.size(),3):
		var mid=[]
		for j in 3:
			var a=indices[i+j]
			var b=indices[i+(j+1)%3]
			var pair=Vector2i(mini(a,b),maxi(a,b))
			if not edges.has(pair):
				edges[pair]=rest.size()
				ns.append(ns[a].lerp(ns[b],.5).normalized())
				var dir=rest[b]-rest[a]
				var arc=(ns[b]*ns[b].dot(dir)-ns[a]*ns[a].dot(dir))*.0625
				var p=rest[a].lerp(rest[b],.5)
				# Avoid rounding open rims, soles or finger creases.
				var weight=smoothstep(.08,.22,p.y)*(1.-smoothstep(.70,.80,absf(p.x)))
				rest.append(p+arc.limit_length(.003)*weight)
				for mv in moves:mv.append(mv[a].lerp(mv[b],.5))
				var influences={}
				for idx in [a,b]:
					for t in range(4*idx,4*idx+4):
						var joint=bones[t]
						influences[joint]=influences.get(joint,0.)+weights[t]
				var keys=influences.keys()
				keys.sort_custom(func(l,r):return influences[l]>influences[r])
				var total=0.
				for k in mini(keys.size(),4):total+=influences[keys[k]]
				for k in 4:
					bones.append(keys[k] if k<keys.size() else 0)
					weights.append(influences[keys[k]]/total if k<keys.size() else 0.)
			mid.append(edges[pair])
		for j in 3:tris.append_array(PackedInt32Array([indices[i+j],mid[j],mid[(j+2)%3]]))
		tris.append_array(PackedInt32Array(mid))
	# Closed socket caps would otherwise cast dark rings across the calf
	# and the shorts. Preserve authored lighting and apply normal changes
	# relative to the subdivided neutral surface.
	var neutral=normals(rest,tris,false,false)
	var bias=PackedVector3Array()
	var colors=PackedColorArray()
	for i in rest.size():
		var p=rest[i]
		var blend=.59*smoothstep(1.087,1.235,p.y)*(1.-smoothstep(1.49,1.545,p.y))*(1.-smoothstep(.60,.729,absf(p.x)))
		bias.append((ns[i]-neutral[i])*(1.-blend))
		colors.append(shade(p))
	var shape_normals=[]
	for motion in moves:
		var target=rest.duplicate()
		for i in rest.size():target[i]+=motion[i]
		var delta=normals(target,tris,false,false)
		for i in rest.size():delta[i]-=neutral[i]
		shape_normals.append(delta)
	var limits=[]
	for j in range(0,tris.size(),3):
		var a=tris[j]
		var b=tris[j+1]
		var c=tris[j+2]
		var h=(rest[a].y+rest[b].y+rest[c].y)/3.
		if absf(h-1.012)>.014 and absf(h-1.073)>.014 and absf(h-.864)>.014 and absf(h-1.516)>.026:continue
		var n=(rest[b]-rest[a]).cross(rest[c]-rest[a])
		limits.append([a,b,c,n.normalized(),n.length()*.19])
	return [refine(rest,tris),tris,bones,weights,moves,bias,shape_normals,limits,colors]

# Flat closures inside the waistband, shorts and collar include narrow
# triangles spanning wide arcs. Keep their projected area positive when
# combining thickness with length changes. Only touch failing triangles.
func protect(points:PackedVector3Array,limits:Array):
	for pass_index in 10:
		var changed=false
		for t in limits:
			var i:int=t[0]
			var j:int=t[1]
			var k:int=t[2]
			var n:Vector3=t[3]
			var ab=points[j]-points[i]
			var ac=points[k]-points[i]
			var deficit:float=t[4]-ab.cross(ac).dot(n)
			if deficit<=.000000001:continue
			var b=ac.cross(n)
			var c=n.cross(ab)
			var a=-b-c
			var scale=deficit/maxf(1.0e-12,a.length_squared()+b.length_squared()+c.length_squared())
			points[i]+=a*scale
			points[j]+=b*scale
			points[k]+=c*scale
			changed=true
		if not changed:break

func fitted_normals(points:PackedVector3Array,info:Array)->PackedVector3Array:
	var bias:PackedVector3Array=info[5]
	var result=normals(points,info[1],false,false)
	for i in result.size():
		var n=result[i]+bias[i]
		if n.length_squared()>.04:result[i]=n.normalized()
	return result

func surface(key,s,original,v):
	var tag=key+str(s)
	if not surfaces.has(tag):surfaces[tag]=prepare(original,s)
	var info=surfaces[tag]
	var points:PackedVector3Array=info[0].duplicate()
	for i in points.size():
		var p=points[i]
		points[i]=point(p,v,1.)
		if key=="BaseTorso" and p.y<1.067:
			points[i].z-=.013*(1.-smoothstep(1.02,1.067,p.y))*smoothstep(.04,.09,p.z)
	protect(points,info[7])
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_INDEX]=info[1]
	if key=="BaseTorso" or key=="Feet" or (key=="BaseLegs" and s==1):data[Mesh.ARRAY_COLOR]=info[8]
	data[Mesh.ARRAY_BONES]=info[2]
	data[Mesh.ARRAY_WEIGHTS]=info[3]
	var base_ns=fitted_normals(points,info)
	data[Mesh.ARRAY_NORMAL]=base_ns
	var shapes:Array[Array]=[]
	for k in info[4].size():
		var move:PackedVector3Array=info[4][k]
		var delta:PackedVector3Array=info[6][k]
		var ns=base_ns.duplicate()
		var target=points.duplicate()
		for i in points.size():
			target[i]+=move[i]
			ns[i]=(ns[i]+delta[i]).normalized()
		var shape=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=target
		shape[Mesh.ARRAY_NORMAL]=ns
		shapes.append(shape)
	return [data,shapes]
