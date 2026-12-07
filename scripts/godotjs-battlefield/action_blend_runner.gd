extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func near(a:Array,b:Array)->bool:
 for i in a.size():
  for j in 3:
   if not a[i][j].is_equal_approx(b[i][j]):return false
 return true
func run():
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var cases:=0
 for definition in catalog.units:
  var actor=preload("res://actor.gd").new();add_child(actor)
  actor.setup(load("res://generated/"+definition.id+".glb"),definition,0.);actor.paused=true
  actor.clock=.1;actor.sample();var first:Array=actor.action_blend.pose()
  actor.clock=.7;actor.sample()
  if not check(not near(first,actor.action_blend.pose()),"Idle frozen: "+definition.id):return
  var position:Vector3=actor.position
  for slot in ["move","idle",actor.attack_slot(),"idle"]:
   var previous:Array=actor.action_blend.pose()
   actor.set_action(slot)
   if not check(near(previous,actor.action_blend.pose()),"Transition snapped on entry: "+slot):return
   var time:float=actor.clock
   actor.sample();actor.sample()
   if not check(actor.clock==time and near(previous,actor.action_blend.pose()),"Sampling changed clock or caused blend feedback"):return
   actor.action_blend.elapsed=actor.action_blend.duration*.5
   actor.clock+=actor.action_blend.elapsed;actor.sample()
   if not check(not near(previous,actor.action_blend.pose()),"Blend did not progress"):return
   var halfway:Array=actor.action_blend.pose();actor.sample()
   if not check(near(halfway,actor.action_blend.pose()),"Repeated sample drifted"):return
   actor.action_blend.elapsed=actor.action_blend.duration;actor.sample()
   var finished:Array=actor.action_blend.pose();actor.sample()
   if not check(actor.action_blend.source.is_empty() and near(finished,actor.action_blend.pose()),"Blend did not hand off to live animation"):return
   if not check(actor.position==position,"Blend moved actor root"):return
   cases+=1
  actor.set_action("move");actor.action_blend.elapsed=.04;actor.sample()
  var interrupted:Array=actor.action_blend.pose();actor.set_action(actor.attack_slot())
  if not check(near(interrupted,actor.action_blend.pose()),"Interrupted transition snapped"):return
  actor.set_action("death")
  if not check(actor.action_blend.source.is_empty(),"Death incorrectly blended"):return
  actor.queue_free();await get_tree().process_frame
 print("ACTION_BLEND_PASS cases=",cases," idle playback, continuity, interruption, clocks, no sampling drift, root preservation")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
