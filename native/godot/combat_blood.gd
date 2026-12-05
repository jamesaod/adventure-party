extends Node2D
## Original startArrowBlood/sampleArrowBloodOffset/drawArrowBloodBurst.
## Fixed trajectories, 16 bursts maximum, no permanent stains or pools.
var view:Node3D
var bursts:Array=[]
var rng:=RandomNumberGenerator.new()
var particles:MultiMeshInstance3D
func _ready()->void:
 rng.randomize();set_process(false)
 particles=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
 mm.mesh=QuadMesh.new();mm.instance_count=768;mm.visible_instance_count=0;particles.multimesh=mm
 var material:=ShaderMaterial.new();material.shader=load("res://combat_particle.gdshader");particles.material_override=material
 particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;particles.extra_cull_margin=1.;add_child(particles)
# Keep the emitter on the posed body, including death animation and settling.
func anchor_position(burst:Dictionary)->Vector3:
 var actor=burst.actor.get_ref()
 if not is_instance_valid(actor):return burst.origin
 if burst.bone>=0:
  return actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(burst.bone)*burst.local_origin
 return actor.to_global(burst.local_origin)

func emit_burst(actor:Node3D,death:bool,hit:Dictionary={},direction:Vector3=Vector3.ZERO)->void:
 if not actor.is_visible_in_tree():return
 if bursts.size()>=16:bursts.clear() # Original recycles all expired trajectories at capacity.
 var bone:int=hit.get("bone",-1)
 if death and bone<0:
  for index in actor.skeleton.get_bone_count():
   if "spine" in actor.skeleton.get_bone_name(index).to_lower():bone=index;break
 var anchor:Transform3D=actor.global_transform
 if bone>=0:anchor=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone)
 var origin:Vector3=hit.get("point",anchor.origin)
 var cone:bool=not hit.is_empty() and direction.length_squared()>0.0001
 var axis:Vector3=direction.normalized()
 var side:Vector3=axis.cross(Vector3.UP).normalized()
 if side.length_squared()<0.001:side=Vector3.RIGHT
 var second:Vector3=axis.cross(side).normalized()
 var drops:Array=[];var count:=(8+rng.randi_range(0,4))*(4 if death else 1)
 for i in count:
  var angle:=rng.randf()*TAU;var radius:=96*(1-pow(1-rng.randf(),1.0/3.0))
  var offset:=preload("res://corpse_placement.gd").to_world(Vector2(cos(angle)*radius,sin(angle)*radius*31.5/64))
  if cone:
   # Ten degree half-angle around the incoming arrow at the actual surface hit.
   var cosine:=lerpf(cos(deg_to_rad(10.0)),1.0,rng.randf())
   var radial:=sqrt(1.0-cosine*cosine)
   offset=(axis*cosine+(side*cos(angle)+second*sin(angle))*radial)*rng.randf_range(0.15,0.65)
  var end:=origin+offset;var last:=origin
  # Native map-edge/tree exclusion replaces the legacy architectural ray query.
  for step in range(1,33):
   var p:=origin.lerp(end,step/32.0);var cell:=preload("res://movement_rules.gd").from_world(p)
   if not preload("res://movement_rules.gd").inside(view.controller.field,cell) or preload("res://movement_rules.gd").key(cell) in view.controller.field.blocked:end=last;break
   last=p
  var up:=8+rng.randf()*14;var duration:=(up+sqrt(up*up+2*120*12))/120
  drops.append({"end":end,"up":up,"duration":duration,"delay":3*duration*i/(count-1) if death else 0.0,"size":0.65+rng.randf()*0.8,"cone":cone})
 bursts.append({"origin":origin,"age":0.0,"drops":drops,"actor":weakref(actor),"bone":bone,"local_origin":anchor.affine_inverse()*origin})
 set_process(true)
func _process(delta:float)->void:
 for burst in bursts:burst.age+=delta
 bursts=bursts.filter(func(b):return b.drops.any(func(d):return b.age<d.delay+d.duration))
 sync_particles();set_process(not bursts.is_empty())
func sync_particles()->void:
 if not is_instance_valid(particles):return
 particles.multimesh.visible_instance_count=0
 if not is_instance_valid(view) or not is_instance_valid(view.camera):return
 var count:=0
 var pixel:float=view.camera.size/maxf(1.,view.camera.get_viewport().get_visible_rect().size.y)
 for burst in bursts:
  var actor=burst.actor.get_ref()
  if not is_instance_valid(actor) or not actor.is_visible_in_tree():continue
  for drop in burst.drops:
   var age:float=burst.age-drop.delay
   if age<0 or age>=drop.duration:continue
   var p:Vector3=anchor_position(burst)+(drop.end-burst.origin)*(age/drop.duration)
   if drop.cone:p.y-=0.7*age*age
   else:p.y+=maxf(0,12+drop.up*age-60*age*age)*1.5/64
   if view.camera.is_position_behind(p):continue
   var size:float=drop.size*pixel*2.
   particles.multimesh.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(size,size*1.45,size)),p))
   particles.multimesh.set_instance_custom_data(count,Color(p.x,p.z,.9,0.))
   count+=1
 particles.multimesh.visible_instance_count=count
