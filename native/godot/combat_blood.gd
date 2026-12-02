extends Node2D
## Original startArrowBlood/sampleArrowBloodOffset/drawArrowBloodBurst.
## Fixed trajectories, 16 bursts maximum, no permanent stains or pools.
var view:Node3D
var bursts:Array=[]
var rng:=RandomNumberGenerator.new()
func _ready()->void:rng.randomize();set_process(false)
func emit_burst(actor:Node3D,death:bool)->void:
 if not actor.is_visible_in_tree():return
 if bursts.size()>=16:bursts.clear() # Original recycles all expired trajectories at capacity.
 var origin:Vector3=actor.death_placement.end if death and not actor.death_placement.is_empty() else actor.position
 var drops:Array=[];var count:=(8+rng.randi_range(0,4))*(4 if death else 1)
 for i in count:
  var angle:=rng.randf()*TAU;var radius:=96*(1-pow(1-rng.randf(),1.0/3.0))
  var offset:=preload("res://corpse_placement.gd").to_world(Vector2(cos(angle)*radius,sin(angle)*radius*31.5/64))
  var end:=origin+offset;var last:=origin
  # Native map-edge/tree exclusion replaces the legacy architectural ray query.
  for step in range(1,33):
   var p:=origin.lerp(end,step/32.0);var cell:=preload("res://movement_rules.gd").from_world(p)
   if not preload("res://movement_rules.gd").inside(view.controller.field,cell) or preload("res://movement_rules.gd").key(cell) in view.controller.field.blocked:end=last;break
   last=p
  var up:=8+rng.randf()*14;var duration:=(up+sqrt(up*up+2*120*12))/120
  drops.append({"end":end,"up":up,"duration":duration,"delay":3*duration*i/(count-1) if death else 0.0,"size":0.65+rng.randf()*0.8})
 bursts.append({"origin":origin,"age":0.0,"drops":drops,"actor":weakref(actor)})
 set_process(true)
func _process(delta:float)->void:
 for burst in bursts:burst.age+=delta
 bursts=bursts.filter(func(b):return b.drops.any(func(d):return b.age<d.delay+d.duration))
 queue_redraw();set_process(not bursts.is_empty())
func _draw()->void:
 if not is_instance_valid(view) or not is_instance_valid(view.camera):return
 for burst in bursts:
  var actor=burst.actor.get_ref()
  if not is_instance_valid(actor) or not actor.is_visible_in_tree():continue
  for drop in burst.drops:
   var age:float=burst.age-drop.delay
   if age<0 or age>=drop.duration:continue
   var p:Vector3=burst.origin.lerp(drop.end,age/drop.duration)
   p.y+=maxf(0,12+drop.up*age-60*age*age)*1.5/64
   if view.camera.is_position_behind(p):continue
   var screen:Vector2=view.camera.unproject_position(p)
   draw_set_transform(screen,0,Vector2(1,1.45))
   draw_circle(Vector2.ZERO,drop.size,Color(0.455,0.094,0.106,0.9),true,-1,true)
 draw_set_transform(Vector2.ZERO)
