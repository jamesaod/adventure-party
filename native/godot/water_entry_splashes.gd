extends Node3D
# Independent surface spray. Mud emission and its below-surface clipping stay separate.
const Field=preload("res://outdoor_field.gd")
const SCALE=preload("res://render_scale.gd").AUTHORED_TO_WORLD
const LIMIT:=768
const STEP_LIMIT:=72
const SHEET_LIMIT:=32
const BODY_DROP_LIMIT:=256
const BODY_SHEET_LIMIT:=8
const GRAVITY:=9.81*SCALE
var particles:MultiMeshInstance3D
var drops:Array=[]
var sheets:Array=[]
var feet:Dictionary={}
var recent_foot_impacts:Dictionary={}
var grounded_events:=0
var bodies:Dictionary={}
var body_events:=0
var entry_events:=0
var exit_events:=0
var sheet_view:MultiMeshInstance3D
var rng:=RandomNumberGenerator.new()
var level:=0.
var vat:Node3D
var impulses:Node
func bind_water(material:ShaderMaterial)->void:
 impulses=preload("res://water_impulses.gd").new();add_child(impulses);impulses.prepare(material,SCALE)
func prepare(map:Dictionary,channel:Texture2D)->void:
 level=float(map.settings.level)
 rng.randomize()
 vat=preload("res://water_vat_splashes.gd").new();add_child(vat);vat.prepare(channel,Field.field_bounds,level)
 particles=MultiMeshInstance3D.new()
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
 var droplet_mesh:=SphereMesh.new();droplet_mesh.radius=.5;droplet_mesh.height=1.8;droplet_mesh.radial_segments=8;droplet_mesh.rings=4
 mm.mesh=droplet_mesh;mm.instance_count=LIMIT;mm.visible_instance_count=0
 particles.multimesh=mm;particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 particles.extra_cull_margin=2.
 var material:=ShaderMaterial.new();material.shader=preload("res://water_entry_splashes.gdshader");material.set_shader_parameter("refraction_enabled",true);material.set_shader_parameter("refraction_radius",Vector2(.0075,.0105))
 material.render_priority=1
 material.set_shader_parameter("channel",channel);material.set_shader_parameter("stream_bounds",Field.field_bounds)
 material.set_shader_parameter("water_level",level);material.set_shader_parameter("vertical_scale",SCALE)
 particles.material_override=material;add_child(particles)
 sheet_view=MultiMeshInstance3D.new()
 var sheet_mm:=MultiMesh.new();sheet_mm.transform_format=MultiMesh.TRANSFORM_3D;sheet_mm.use_custom_data=true
 var sheet_mesh:=PlaneMesh.new();sheet_mesh.size=Vector2.ONE;sheet_mesh.subdivide_width=20;sheet_mesh.subdivide_depth=5
 sheet_mm.mesh=sheet_mesh;sheet_mm.instance_count=SHEET_LIMIT;sheet_mm.visible_instance_count=0
 sheet_view.multimesh=sheet_mm;sheet_view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;sheet_view.extra_cull_margin=1.
 var sheet_material:=ShaderMaterial.new();sheet_material.shader=preload("res://movement_water_sheet.gdshader");sheet_material.render_priority=1
 for parameter in ["channel","stream_bounds","water_level","vertical_scale"]:sheet_material.set_shader_parameter(parameter,material.get_shader_parameter(parameter))
 sheet_view.material_override=sheet_material;add_child(sheet_view);set_process(false)
func surface(point:Vector2)->float:
 # Same bilinear blue-channel depression as the rendered water plane.
 var uv:Vector2=(point-Vector2(Field.field_bounds.x,Field.field_bounds.y))/Vector2(Field.field_bounds.z,Field.field_bounds.w)*Field.field_size-Vector2(.5,.5)
 var ix:=int(floor(uv.x));var iz:=int(floor(uv.y));var u:=uv.x-ix;var v:=uv.y-iz
 var blue:=0.
 for z in 2:
  for x in 2:
   var index:int=(clampi(iz+z,0,Field.field_size-1)*Field.field_size+clampi(ix+x,0,Field.field_size-1))*4+2
   blue+=Field.values[index]*(u if x==1 else 1.-u)*(v if z==1 else 1.-v)
 return (level-blue*.0015+.005)*SCALE
func foot_scale(area:float)->float:
 return clampf(sqrt(maxf(.0001,area))/.2,.25,8.)
func foot_area(corners:PackedVector3Array,basis:Basis)->float:
 # Bone-local dimensions avoid yaw-dependent inflation of a world-space AABB.
 var lo:=Vector3(INF,INF,INF);var hi:=-lo
 for corner in corners:lo=lo.min(corner);hi=hi.max(corner)
 var extent:Vector3=hi-lo
 var sizes:Array[float]=[extent.x*basis.x.length(),extent.y*basis.y.length(),extent.z*basis.z.length()]
 sizes.sort()
 return maxf(.0001,sizes[1]*sizes[2])
func emit_step(contact:Dictionary)->void:
 var velocity:Vector3=contact.get("movement_velocity",Vector3.ZERO)
 var speed:float=Vector2(velocity.x,velocity.z).length()
 if speed<=.03*SCALE:return
 var point:=Vector3(contact.x,0,contact.z)
 if emit_foot_impact(str(contact.id),point,speed,float(contact.length)*float(contact.width),velocity):grounded_events+=1
func emit_foot_impact(id:String,point:Vector3,speed:float,area:float,velocity:Vector3)->bool:
 if Field.sample(point.x,point.z).y<=.003:return false
 var now:int=Time.get_ticks_msec()
 if now-int(recent_foot_impacts.get(id,-100000))<220:return false
 recent_foot_impacts[id]=now
 emit_impact(point,speed,area,velocity)
 return true
func emit_impact(point:Vector3,speed:float,area:float,velocity:Vector3,budget:int=STEP_LIMIT,spray:bool=true,body:bool=false)->int:
 if speed<=.03*SCALE or budget<=0 or Field.sample(point.x,point.z).y<=.003:return 0
 var at:=Vector3(point.x,surface(Vector2(point.x,point.z)),point.z)
 if spray and impulses!=null:impulses.emit_at(at,clampf(speed/SCALE*.35,.25,1.5))
 if spray and not body:vat.emit_at(at,velocity,area,Field.sample(point.x,point.z).y)
 # Game-tuned response in authored metres/second, not a full fluid solver.
 var size_scale:float=foot_scale(area)
 var motion_scale:float=sqrt(size_scale)
 var strength:float=clampf(speed/(speed+1.5*motion_scale),0.,1.)
 var count:int=mini(budget,clampi(int(ceil((12.+strength*36.)*size_scale)),6,STEP_LIMIT))
 if not spray:count=0
 var radius:float=.13*size_scale
 var direction:Vector3=Vector3(velocity.x,0,velocity.z).normalized()
 if direction.length_squared()<.01:direction=Vector3.FORWARD
 if body:
  if sheets.size()>=SHEET_LIMIT:sheets.pop_front()
  sheets.append({"p":Vector3(point.x,surface(Vector2(point.x,point.z)),point.z),"heading":atan2(direction.x,direction.z),"age":0.,"life":(.42+strength*.18)*motion_scale,"radius":radius,"height":(.045+strength*.12)*size_scale,"seed":rng.randf()})
 for i in count:
  if drops.size()>=LIMIT:drops.pop_front()
  var angle:float=atan2(direction.z,direction.x)+rng.randf_range(-1.3,1.3)
  var outward:=Vector3(cos(angle),0,sin(angle))
  var p:Vector3=point+outward*radius*rng.randf_range(.35,1.)
  if Field.sample(p.x,p.z).y<=.003:p=point
  p.y=surface(Vector2(p.x,p.z))+.004
  var launch:float=lerpf(.18,1.8,strength)*SCALE*motion_scale*rng.randf_range(.8,1.2)
  var v:Vector3=outward*lerpf(.08,1.,strength)*SCALE*motion_scale*rng.randf_range(.6,1.2)+Vector3(velocity.x,0,velocity.z).limit_length(1.5*SCALE*motion_scale)*.2
  v.y=launch
  drops.append({"p":p,"v":v,"age":0.,"life":2.*launch/GRAVITY+.08,"size":lerpf(.006,.016,strength)*pow(size_scale,.65)*rng.randf_range(.7,1.3)})
 set_process(true);sync()
 return count
# Body samples reuse cached articulated bounds, including scaled giant rigs.
func body_samples(actor:Node3D)->Dictionary:
 var result:Dictionary={}
 for bone in actor.snow_body_shapes:
  var box:Dictionary=actor.snow_body_shapes[bone]
  var corners:PackedVector3Array=[]
  for x in [box.lo.x,box.hi.x]:
   for y in [box.lo.y,box.hi.y]:
    for z in [box.lo.z,box.hi.z]:corners.append(Vector3(x,y,z))
  var transform:Transform3D=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone)
  var lo:=Vector3(INF,INF,INF);var hi:=-lo
  for corner in corners:
   var p:Vector3=transform*corner;lo=lo.min(p);hi=hi.max(p)
  result[bone]={"p":Vector3((lo.x+hi.x)*.5,lo.y,(lo.z+hi.z)*.5),"area":foot_area(corners,transform.basis)}
 return result
func watch_body(actor:Node3D,restart:bool=false)->void:
 var id:int=actor.get_instance_id()
 if not restart and bodies.has(id) and bodies[id].action==actor.action:return
 bodies[id]={"action":actor.action,"previous":body_samples(actor),"hit":{},"age":0.,"still":0.,"drops":0,"sheets":0,"done":actor.settled_death}
func update_body(actor:Node3D,delta:float)->void:
 var state:Dictionary=bodies[actor.get_instance_id()]
 if state.done or delta<=0.:return
 state.age+=delta
 var samples:Dictionary=body_samples(actor)
 var changed:=false
 for bone in samples:
  if not state.previous.has(bone):continue
  var old:Vector3=state.previous[bone].p;var now:Vector3=samples[bone].p
  if old.distance_squared_to(now)>.000001:changed=true
  if state.hit.has(bone):continue
  var a:float=old.y-surface(Vector2(old.x,old.z))
  var b:float=now.y-surface(Vector2(now.x,now.z))
  if a<=0. or b>0. or delta>.2:continue
  var velocity:Vector3=(now-old)/delta
  if velocity.y>=-.015 or old.distance_to(now)>1.5*maxf(1.,foot_scale(samples[bone].area)):continue
  var at:Vector3=old.lerp(now,clampf(a/maxf(.00001,a-b),0.,1.))
  if Field.sample(at.x,at.z).y<=.003:continue
  state.hit[bone]=true
  if state.sheets>=BODY_SHEET_LIMIT or state.drops>=BODY_DROP_LIMIT:continue
  var outward:Vector3=at-actor.global_position;outward.y=0.
  if outward.length_squared()>.0001:velocity.x=outward.normalized().x*absf(velocity.y);velocity.z=outward.normalized().z*absf(velocity.y)
  var count:int=emit_impact(at,absf(velocity.y),samples[bone].area,velocity,mini(STEP_LIMIT,BODY_DROP_LIMIT-int(state.drops)),true,true)
  if count>0:
   state.drops+=count;state.sheets+=1;body_events+=1
 state.previous=samples
 state.still=0. if changed else float(state.still)+delta
 # Keep a tiny completed record to prevent re-emission while lying still.
 if actor.settled_death or (actor.action!="death" and state.age>1. and state.still>.4) or state.age>10. or state.sheets>=BODY_SHEET_LIMIT or state.drops>=BODY_DROP_LIMIT:
  state.done=true;state.previous.clear();state.hit.clear()
# Sample cached posed foot boxes only for moving actors; no mesh readback.
func update_actors(actors:Array,delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_update_actors(actors,delta)
 preload("res://combat_profiler.gd").finish("Water / actor contacts",stamp)

func _profiled_update_actors(actors:Array,delta:float)->void:
 var now:int=Time.get_ticks_msec()
 for id in recent_foot_impacts.keys():
  if now-int(recent_foot_impacts[id])>2000:recent_foot_impacts.erase(id)
 var present_bodies:Dictionary={}
 for actor in actors:
  if not is_instance_valid(actor):continue
  var id:int=actor.get_instance_id()
  if actor.action=="death" or "prone" in actor.action:
   present_bodies[id]=true
   if not bodies.has(id) or bodies[id].action!=actor.action:watch_body(actor)
   update_body(actor,delta)
 for id in bodies.keys():
  if not present_bodies.has(id):bodies.erase(id)
 var present:Dictionary={}
 for actor in actors:
  if actor.action!="move":continue
  for bone in actor.snow_foot_shapes:
   var corners:PackedVector3Array=actor.snow_foot_shapes[bone]
   if corners.is_empty():continue
   var transform:Transform3D=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone)
   var lo:=Vector3(INF,INF,INF);var hi:=-lo
   for corner in corners:
    var p:Vector3=transform*corner;lo=lo.min(p);hi=hi.max(p)
   var point:=Vector3((lo.x+hi.x)*.5,lo.y,(lo.z+hi.z)*.5)
   var id:String=str(actor.get_instance_id())+":"+str(bone)
   present[id]=true
   track_foot(id,point,foot_area(corners,transform.basis),delta)
 for id in feet.keys():
  if not present.has(id):feet.erase(id)
func track_foot(id:String,point:Vector3,area:float,delta:float)->void:
 if delta<=0.:return
 var size_scale:float=foot_scale(area)
 var shed_duration:float=.22*sqrt(size_scale)
 var wet:bool=Field.sample(point.x,point.z).y>.003
 var height:float=point.y-surface(Vector2(point.x,point.z))
 if not feet.has(id):
  feet[id]={"p":point,"height":height,"under":wet and height<0.,"shed":0.,"credit":0.}
  return
 var state:Dictionary=feet[id]
 var velocity:Vector3=(point-state.p)/delta
 var speed:float=velocity.length()
 # Ignore teleports and pause discontinuities rather than manufacturing impacts.
 if delta>.2 or point.distance_to(state.p)>1.5*maxf(1.,size_scale):
  feet.erase(id);return
 var difference:float=float(state.height)-height
 var fraction:float=clampf(float(state.height)/difference,0.,1.) if absf(difference)>.00001 else .5
 var crossing:Vector3=state.p.lerp(point,fraction)
 if wet and not state.under and height<-.003*size_scale:
  state.under=true
  if velocity.y<-.015:
   entry_events+=1
   emit_foot_impact(id,crossing,speed,area,velocity)
 elif wet and state.under and height>.003*size_scale:
  state.under=false
  if velocity.y>.015:
   exit_events+=1;state.shed=shed_duration;state.credit=.04
 if state.shed>0. and not state.under:
  state.shed=maxf(0.,state.shed-delta);state.credit+=delta
  if state.credit>=.04:
   state.credit=0.
   emit_exit(point,velocity,area,float(state.shed)/shed_duration)
 if not wet:state.under=false
 state.p=point;state.height=height
func emit_exit(point:Vector3,velocity:Vector3,area:float,strength:float)->void:
 var size_scale:float=foot_scale(area)
 var radius:float=.05*size_scale
 var count:int=clampi(int(ceil(7.*size_scale)),3,24)
 for i in count:
  if drops.size()>=LIMIT:drops.pop_front()
  var p:Vector3=point+Vector3(rng.randf_range(-radius,radius),.008,rng.randf_range(-radius,radius))
  var v:Vector3=velocity.limit_length(3.*sqrt(size_scale))*rng.randf_range(.3,.65)+Vector3(rng.randf_range(-.12,.12),0,rng.randf_range(-.12,.12))*sqrt(size_scale)
  v.y=maxf(v.y,(.8+strength*.5)*SCALE*sqrt(size_scale))
  drops.append({"p":p,"v":v,"age":0.,"life":.9*sqrt(size_scale),"size":rng.randf_range(.007,.019)*pow(size_scale,.65)*(.65+.35*strength)})
 set_process(true);sync()
func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Water / splash simulation",stamp)

func _profiled_process(delta:float)->void:
 for sheet in sheets:sheet.age+=delta
 sheets=sheets.filter(func(sheet):return sheet.age<sheet.life)
 for d in drops:
  d.age+=delta
  d.p+=d.v*delta+Vector3(0,-.5*GRAVITY*delta*delta,0)
  d.v.y-=GRAVITY*delta
 drops=drops.filter(func(d):return d.age<d.life and d.p.y>=surface(Vector2(d.p.x,d.p.z)) and Field.sample(d.p.x,d.p.z).y>.001)
 sync();set_process(not drops.is_empty() or not sheets.is_empty())
func sync()->void:
 sheet_view.multimesh.visible_instance_count=sheets.size()
 for i in sheets.size():
  var sheet:Dictionary=sheets[i]
  sheet_view.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,sheet.heading).scaled(Vector3(sheet.radius,sheet.height,sheet.radius)),sheet.p))
  sheet_view.multimesh.set_instance_custom_data(i,Color(sheet.age/sheet.life,sheet.seed,0,1))
 particles.multimesh.visible_instance_count=drops.size()
 for i in drops.size():
  var d:Dictionary=drops[i]
  particles.multimesh.set_instance_transform(i,Transform3D((Basis(Quaternion(Vector3.UP,d.v.normalized())) if d.v.length_squared()>.000001 else Basis.IDENTITY).scaled(Vector3.ONE*d.size),d.p))
  particles.multimesh.set_instance_custom_data(i,Color(d.age/d.life,0,0,1))
