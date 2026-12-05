extends Node3D
# Bounded presentation-only pool; local snow eligibility stays on the GPU.
const LIMIT:=512
var particles:MultiMeshInstance3D
var drops:Array=[]
var rng:=RandomNumberGenerator.new()
func _ready()->void:
 rng.randomize();set_process(false)
 particles=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
 mm.mesh=QuadMesh.new();mm.instance_count=LIMIT;mm.visible_instance_count=0;particles.multimesh=mm
 var material:=ShaderMaterial.new();material.shader=load("res://combat_particle.gdshader");material.set_shader_parameter("snow_mode",true);particles.material_override=material
 particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;particles.extra_cull_margin=1.;add_child(particles)
func emit_step(point:Vector3,direction:Vector3)->void:
 direction.y=0.;direction=direction.normalized()
 var origin:=Vector3(point.x,preload("res://outdoor_field.gd").elevation(point.x,point.z),point.z)
 for i in 12:
  if drops.size()>=LIMIT:drops.pop_front()
  var side:=Vector3(rng.randf_range(-.22,.22),0.,rng.randf_range(-.22,.22))
  drops.append({"origin":origin,"velocity":direction*rng.randf_range(.08,.28)+side+Vector3.UP*rng.randf_range(.35,.7),"age":0.,"life":rng.randf_range(.3,.55),"size":rng.randf_range(.009,.022)})
 set_process(true)
func _process(delta:float)->void:
 for drop in drops:drop.age+=delta
 drops=drops.filter(func(d):return d.age<d.life and d.velocity.y*d.age-1.4*d.age*d.age>=0.)
 var index:=0
 for drop in drops:
  var p:Vector3=drop.origin+drop.velocity*drop.age-Vector3.UP*1.4*drop.age*drop.age
  var size:float=drop.size
  particles.multimesh.set_instance_transform(index,Transform3D(Basis.from_scale(Vector3.ONE*size),p))
  particles.multimesh.set_instance_custom_data(index,Color(drop.origin.x,drop.origin.z,.8*(1.-drop.age/drop.life),1.));index+=1
 particles.multimesh.visible_instance_count=index;set_process(not drops.is_empty())
