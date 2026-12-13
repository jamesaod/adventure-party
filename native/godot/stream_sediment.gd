extends Node3D
const Field=preload("res://outdoor_field.gd")
const LIMIT:=256
var flow=preload("res://stream_flow.gd").new()
var particles:MultiMeshInstance3D
var shadow:MultiMeshInstance3D
var drops:Array=[]
var falls:Dictionary={}
var splashes
var rng:=RandomNumberGenerator.new()
var water_level:=0.
func prepare(map:Dictionary,channel:Texture2D)->void:
 splashes=preload("res://water_entry_splashes.gd").new();add_child(splashes);splashes.prepare(map,channel)
 flow.prepare(map);water_level=(float(map.settings.level)+.005)*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 rng.randomize();particles=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=QuadMesh.new();mm.instance_count=LIMIT;mm.visible_instance_count=0;particles.multimesh=mm
 var material:=ShaderMaterial.new();material.shader=preload("res://stream_sediment.gdshader");material.render_priority=-1
 material.set_shader_parameter("channel",channel);material.set_shader_parameter("stream_bounds",Field.field_bounds);material.set_shader_parameter("water_level",float(map.settings.level));material.set_shader_parameter("vertical_scale",preload("res://render_scale.gd").AUTHORED_TO_WORLD)
 shadow=MultiMeshInstance3D.new();var shadow_mm:=MultiMesh.new();shadow_mm.transform_format=MultiMesh.TRANSFORM_3D;shadow_mm.use_custom_data=true
 var plane:=PlaneMesh.new();plane.size=Vector2.ONE;plane.subdivide_width=4;plane.subdivide_depth=4;shadow_mm.mesh=plane;shadow_mm.instance_count=LIMIT;shadow_mm.visible_instance_count=0
 shadow.multimesh=shadow_mm;shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;shadow.extra_cull_margin=2.
 var shadow_material:=ShaderMaterial.new();shadow_material.shader=preload("res://stream_sediment_shadow.gdshader");shadow_material.render_priority=-2
 for name in ["channel","stream_bounds","water_level","vertical_scale"]:shadow_material.set_shader_parameter(name,material.get_shader_parameter(name))
 shadow.material_override=shadow_material;add_child(shadow)
 particles.material_override=material;particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;particles.extra_cull_margin=1.;add_child(particles);set_process(false)
func emit_step(contact:Dictionary)->void:
 var state:Vector2=Field.sample(contact.x,contact.z)
 var bottom:float=Field.elevation(contact.x,contact.z)
 if state.y<=.003 or bottom>=water_level-.008:return
 var size:float=clampf(maxf(contact.width,contact.length)*.8,.06,.65)
 for i in 4:
  if drops.size()>=LIMIT:drops.pop_front()
  var p:=Vector3(contact.x,bottom+.015,contact.z)
  drops.append({"p":p,"age":0.,"life":rng.randf_range(2.5,4.),"size":size,"spread":Vector2(rng.randf_range(-.025,.025),rng.randf_range(-.025,.025)),"seed":rng.randf()})
 set_process(true);sync()
# Poll only active falls; settled corpses do not retain an update cost.
func watch_fall(actor:Node3D)->void:
 splashes.watch_body(actor,true)
 falls[actor.get_instance_id()]={"actor":weakref(actor),"age":0.}
 set_process(true)
func emit_body_outline(contacts:Array)->int:
 var emitted:=0
 for contact in contacts:
  var center:=Vector2(contact.x,contact.z)
  var half:=Vector2(contact.length,contact.width)*.5
  var count:int=clampi(int(ceil((half.x+half.y)*8.)),8,24)
  for i in count:
   var angle:float=TAU*float(i)/count
   var point:Vector2=center+Vector2(cos(angle)*half.x,sin(angle)*half.y).rotated(contact.angle)
   var inside:=false
   for other in contacts:
    if other.id==contact.id:continue
    var local:Vector2=(point-Vector2(other.x,other.z)).rotated(-float(other.angle))
    var radius:=Vector2(maxf(other.length*.5,.001),maxf(other.width*.5,.001))
    if (local/radius).length_squared()<.9:inside=true;break
   if inside or Field.sample(point.x,point.y).y<=.003:continue
   var bottom:float=Field.elevation(point.x,point.y)
   if bottom>=water_level-.008:continue
   var size:float=clampf(contact.width*.9,.12,.65)
   for j in 2:
    if drops.size()>=LIMIT:drops.pop_front()
    drops.append({"p":Vector3(point.x,minf(bottom+.025,water_level-.008),point.y),"age":0.,"life":rng.randf_range(3.5,5.),"size":size,"spread":(point-center).normalized()*.06,"seed":rng.randf()})
   emitted+=1
   if emitted>=48:break
  if emitted>=48:break
 if emitted>0:set_process(true);sync()
 return emitted
func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Water / sediment",stamp)

func _profiled_process(delta:float)->void:
 for id in falls.keys():
  var fall:Dictionary=falls[id];fall.age+=delta
  var actor=fall.actor.get_ref()
  if not is_instance_valid(actor) or fall.age>10.:
   falls.erase(id);continue
  if actor.settled_death:
   emit_body_outline(preload("res://snow_body_shape.gd").contacts(actor))
   falls.erase(id)

 for d in drops:
  d.age+=delta
  var v:Vector2=flow.velocity(Vector2(d.p.x,d.p.z))+d.spread
  var next:Vector3=d.p+Vector3(v.x,0,v.y)*delta
  if Field.sample(next.x,next.z).y>.001:d.p=next
  d.p.y=minf(water_level-.008,maxf(Field.elevation(d.p.x,d.p.z)+.008,d.p.y+.025*delta))
 drops=drops.filter(func(d):return d.age<d.life)
 sync();set_process(not drops.is_empty() or not falls.is_empty())
func sync()->void:
 particles.multimesh.visible_instance_count=drops.size()
 shadow.multimesh.visible_instance_count=drops.size()
 for i in drops.size():
  var d:Dictionary=drops[i];var size:float=d.size*(1.+d.age*.45)
  particles.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(size,size,size)),d.p))
  particles.multimesh.set_instance_custom_data(i,Color(d.age/d.life,d.seed,0,1))
  var drift:Vector2=flow.velocity(Vector2(d.p.x,d.p.z))
  var heading:float=atan2(-drift.y,drift.x) if drift.length_squared()>.0001 else 0.
  shadow.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,heading).scaled(Vector3(size*1.35,1.,size*.85)),Vector3(d.p.x,0.,d.p.z)))
  shadow.multimesh.set_instance_custom_data(i,Color(d.age/d.life,d.seed,clampf(1.-maxf(0.,d.p.y-Field.elevation(d.p.x,d.p.z))*2.,.25,1.),1))
