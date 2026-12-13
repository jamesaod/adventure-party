extends Node
const Profiler=preload("res://combat_profiler.gd")
func _ready():call_deferred("run")
func run():
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var definition:Dictionary={}
 for unit in catalog.units:
  if unit.id=="orc-warrior":definition=unit
 var actors:Array=[]
 var scene=load("res://generated/"+definition.id+".glb")
 for i in 24:
  var actor=preload("res://actor.gd").new();add_child(actor)
  actor.setup(scene,definition,i*.137);actor.paused=true;actor.position.x=i*2.;actors.append(actor)
 for action in ["idle","move",actors[0].attack_slot()]:
  for actor in actors:actor.set_action(action);actor.action_blend.elapsed=1.
  Profiler.reset(true)
  for frame in 150:
   for i in actors.size():
    actors[i].clock=frame/60.+i*.137;actors[i].sample()
   Profiler.frame()
  print("REPEATED_POSE_PROFILE ",action," ",JSON.stringify(Profiler.snapshot()))
 Profiler.reset(false)
 # Best case for exact pose sharing: all actors at the same clip time.
 # Compare only the native sampling versus pose capture/copy stage.
 for action in ["idle","move",actors[0].attack_slot()]:
  for actor in actors:actor.set_action(action);actor.action_blend.elapsed=1.
  var totals:={"native":0,"shared":0}
  for frame in 140:
   var time:float=frame*.013
   var slot:Dictionary=definition.assignments[action]
   var span:float=maxf(.0001,float(slot.end)-float(slot.start))
   var at:float=time*float(slot.get("speed",1.))
   at=fposmod(at,span) if slot.get("loop",false) else minf(at,span)
   at+=float(slot.start)
   for mode in (["native","shared"] if frame%2==0 else ["shared","native"]):
    var began:int=Time.get_ticks_usec()
    if mode=="native":
     for actor in actors:actor.player.seek(at,true)
    else:
     actors[0].player.seek(at,true)
     var pose:Array=actors[0].action_blend.pose()
     for i in range(1,actors.size()):actors[i].action_blend.write(pose)
    if frame>=20:totals[mode]+=Time.get_ticks_usec()-began
   for actor in actors:actor.skeleton.force_update_all_bone_transforms()
   var expected:PackedFloat32Array=actors[0].pose_signature()
   for actor in actors:
    assert(actor.pose_signature()==expected,"Shared pose differs")
  print("REPEATED_POSE_SHARING ",action," ",JSON.stringify({"native_us":totals.native/120.,"shared_capture_copy_us":totals.shared/120.,"actors":24}))
 print("REPEATED_POSE_PASS actors=24 independent phases")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
