extends Node3D
## Compute demand from the full schedule, independently of the visible actor pool.
## Only nearby flames have nodes. A smaller pool supplies the actual local lights.
const BUDGET=22
var town
var awake={}
var bedside={}
var floors={}
var nearby=[]
var sources=[]
var lamps=[]
var daylight=1.
var minute=0.
var tending={}

func setup(city):
	town=city
	for i in BUDGET:
		var light=OmniLight3D.new()
		light.visible=false
		light.light_specular=.34
		add_child(light)
		lamps.append(light)

func begin(sunlight,now):
	minute=now
	tending.clear()
	daylight=sunlight
	floors.clear()
	awake.clear()
	bedside.clear()
	nearby.clear()

func lighting_time(id):
	# The evening portion of the city's twilight curve, staggered by household.
	return 1111.+7.4*fmod(float(id)*.618034,1.)

func dusk(id):
	if minute<720.:return 1.-smoothstep(.63,.76,daylight)
	return smoothstep(-.035,.12,minute-lighting_time(id))

func wick(p):
	var sign_x=-1. if p.side==0 else 1.
	return p.bed_frame*(town.BEDSIDE*Vector3(sign_x,1,1)-Vector3.UP*.001)

func resident(p,room,routes):
	if daylight>=.81 or not p.in_house:return
	var id=p.room
	if p.travel:
		# The stop can be on the other side of town while someone is leaving.
		id=p.door if p.door>=0 else room.get(routes[p.track][0],p.room)
	if id<0:return
	var level=clampi(roundi((p.floor_y-.104)/town.STOREY),0,town.levels[id]-1)
	var key=Vector2i(id,level)
	if p.task in ["eat","desk"] and p.rest>.95 and absf(minute-lighting_time(id))<.17:
		for site in town.light_sites[key]:
			if site[0]!="candle":continue
			var pt=site[1].origin
			if not tending.has(pt) and p.target.distance_to(town.v2(pt))<.89:
				tending[pt]=p.id
				break
	if dusk(id)<=0.:return
	floors[key]=true
	if p.task=="sleep" and p.change>=0.:
		# Snuff this side as the resident finishes changing. The morning routine
		# retraces the same movement. A second sleeper has a separate lamp.
		if p.change<2.6:reserve(key,p)
		return
	awake[key]=true
	if p.task=="sleep" and level==roundi((p.bed_frame.origin.y-.104)/town.STOREY):
		reserve(key,p)

func reserve(key,p):
	if not bedside.has(key):bedside[key]=[]
	bedside[key].append(wick(p))

func arrange():
	if not town.overhead:
		var viewer=town.player.position
		for floor_key in floors:
			for site in town.light_sites[floor_key]:
				var pt=site[1].origin
				var dist=pt.distance_squared_to(viewer)
				if dist>1296.:continue
				if site[0]=="lamp":
					if not bedside.has(floor_key) or not bedside[floor_key].any(func(q):return pt.distance_squared_to(q)<.001):continue
				elif not awake.has(floor_key):continue
				var weight=dist if town.room_id!=floor_key.x else dist*.025
				nearby.append([weight,site[0],site[1],dusk(floor_key.x),floor_key.x])
		nearby.sort_custom(func(a,b):return a[0]<b[0])
	while sources.size()<nearby.size():
		var flame=MeshInstance3D.new()
		flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		sources.append(flame)
	for j in sources.size():
		var flame=sources[j]
		flame.visible=j<nearby.size()
		if not flame.visible:continue
		var site=nearby[j]
		flame.mesh=town.fixtures["fire" if site[1]=="fire" else "wick"]
		flame.transform=site[2]
	for j in lamps.size():
		var lamp=lamps[j]
		lamp.visible=j<nearby.size()
		if not lamp.visible:continue
		var site=nearby[j]
		var fire=site[1]=="fire"
		var oil=site[1]=="lamp"
		lamp.position=site[2]*Vector3(0,.49,.38) if fire else site[2].origin+Vector3.UP*.084
		lamp.light_color=Color("ff994a" if fire else ("ffbd6e" if oil else "ffca7e"))
		lamp.omni_range=4.6 if fire else (3.9 if oil else 4.2)
		lamp.shadow_enabled=site[4]==town.room_id and j<5
		lamp.shadow_bias=.055
		lamp.shadow_opacity=.42 if oil else .72

func flicker(clock):
	for j in mini(lamps.size(),nearby.size()):
		var site=nearby[j]
		var t=clock+site[2].origin.x*.61+site[2].origin.z
		var intensity=1.+.048*sin(t*8.42)+.03*sin(t*13.8)+.017*cos(t*21.03)
		var power=2.6 if site[1]=="fire" else (1.24 if site[1]=="lamp" else 1.32)
		lamps[j].light_energy=site[3]*intensity*power
		if site[1]!="fire":
			sources[j].scale=Vector3(1.,intensity,1.)*sqrt(site[3])

func face_lamp(p,angle):
	if p.task!="sleep" or p.change<1.7 or p.change>3.14 or dusk(p.home)<=0.:return angle
	var delta=town.v2(wick(p))-p.target
	if delta.length_squared()>.81:return angle
	var turn=smoothstep(1.7,2.38,p.change)*(1.-smoothstep(2.66,3.14,p.change))
	return lerp_angle(angle,atan2(delta.x,delta.y)+(.32 if p.side==0 else -.32),turn)

func reach(p,body,cast):
	if p.task in ["eat","desk"] and p.rest>.95:
		var pt=tending.find_key(p.id)
		if pt==null:return
		var elapsed=(minute-lighting_time(p.room))*6.
		var reach_time=smoothstep(-.91,-.08,elapsed)*(1.-smoothstep(.12,.95,elapsed))
		var hand=body.to_local(pt)
		var arm=-1 if hand.x<0 else 1
		cast.reach_hand(body,"_L" if arm>0 else "_R",arm,hand+Vector3.FORWARD*.085,reach_time)
		return
	if p.task!="sleep" or p.change<1.96 or p.change>=2.94 or dusk(p.home)==0.:return
	var target=body.to_local(wick(p)+Vector3.UP*.09)
	# A few beds are only accessible from the foot. Avoid stretching the arm.
	if Vector2(target.x,target.z).length_squared()>.9 or target.z<-.16:return
	var side=-1 if p.side==0 else 1
	var strength=smoothstep(1.96,2.49,p.change)*(1.-smoothstep(2.6,2.94,p.change))
	cast.reach_hand(body,"_L" if side>0 else "_R",side,target+Vector3.FORWARD*.06,strength)

