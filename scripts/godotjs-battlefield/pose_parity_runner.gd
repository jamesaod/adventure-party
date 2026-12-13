extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func run():
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var results:Array=[];var cases:=0
 for definition in catalog.units:
  var fast=preload("res://actor.gd").new();var old=preload("res://actor_24_94_reference.gd").new()
  old.reference_full_idle=true
  add_child(fast);add_child(old)
  var scene=load("res://generated/"+definition.id+".glb")
  fast.death_random=func():return .25
  old.death_random=func():return .25
  fast.setup(scene,definition,0.);old.setup(scene,definition,0.);fast.paused=true;old.paused=true
  for action in definition.assignments:
   if not fast.player.has_animation(action):continue
   fast.set_action(action);old.set_action(action)
   for t in [0.,.03,.1,.3,.7,1.4,3.]:
    fast.clock=t;old.clock=t;fast.action_blend.elapsed=t;old.action_blend.elapsed=t
    fast.sample();old.sample()
    var a:PackedFloat32Array=fast.pose_signature();var b:PackedFloat32Array=old.pose_signature()
    if not check(a==b,"Pose differs: "+definition.id+" "+action+" "+str(t)):return
    for key in fast.equipment:
     if not check(fast.equipment[key].root.transform==old.equipment[key].root.transform,"Equipment differs: "+key):return
    cases+=1
  fast.set_action("idle");old.set_action("idle");fast.action_blend.elapsed=1.;old.action_blend.elapsed=1.
  old.reference_full_idle=false
  var sums:={"original":0,"optimized":0}
  for i in 400:
   var t:=i*.013;fast.clock=t;old.clock=t
   var ordered:Array=[old,fast] if i%2==0 else [fast,old]
   for actor in ordered:
    var stamp:=Time.get_ticks_usec();actor.sample();var cost:=Time.get_ticks_usec()-stamp
    if i>=40:sums["optimized" if actor==fast else "original"]+=cost
  var row:={"unit":definition.id,"previous_reduced_idle_us":sums.original/360.,"full_motion_idle_us":sums.optimized/360.};results.append(row);print("POSE_BENCHMARK ",JSON.stringify(row))
  fast.free();old.free()
 var file:=FileAccess.open("user://pose-24-95-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
 print("POSE_PARITY_PASS samples=",cases," exact bone and equipment transforms versus unmodified full-motion sampling across all assigned actions")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
