extends SceneTree
const Move=preload("res://movement_rules.gd")
const OldMove=preload("res://movement_rules_24_97_reference.gd")
const Policy=preload("res://enemy_policy.gd")
const OldPolicy=preload("res://enemy_policy_24_97_reference.gd")
class Fixture:
 extends RefCounted
 var field:Dictionary
 var state:Dictionary
 var ai_cost_cache:Dictionary={}
func _initialize():call_deferred("run")
func run():
 preload("res://movement_test.gd").run()
 var rng:=RandomNumberGenerator.new();rng.seed=2498
 var cases:=0;var sums:={"old_reachable":0,"new_reachable":0,"old_search":0,"new_search":0}
 for seed_index in 40:
  var session:=Fixture.new()
  session.field={"id":"fixture","radius":9,"blocked":[],"edges":[],"depths":{}}
  for p in Move.disk(Vector2i.ZERO,9):
   if p!=Vector2i.ZERO and rng.randf()<.13:session.field.blocked.append(Move.key(p))
   session.field.depths[Move.key(p)]=[0.,.4,.8,1.3,1.7,2.2][rng.randi_range(0,5)] if rng.randf()<.4 else 0.
  var unit:={"id":"a","x":0,"y":0,"height":[1.,1.8,4.][seed_index%3],"move":12.,"spent":float(seed_index%4),"alive":true}
  session.state={"units":[unit,{"id":"b","x":1,"y":0,"alive":true}]}
  var start:=Time.get_ticks_usec();var old:=OldMove.reachable(session.field,session.state.units,unit);sums.old_reachable+=Time.get_ticks_usec()-start
  start=Time.get_ticks_usec();var actual:=Move.reachable(session.field,session.state.units,unit);sums.new_reachable+=Time.get_ticks_usec()-start
  assert(actual==old,"Reachable costs or exact paths changed seed "+str(seed_index))
  for archer in [false,true]:
   for scored in [false,true]:
    var target:=Vector2i(7,-3)
    var goal:Callable=Callable() if scored else func(p):return p==target
    var score:Callable=(func(p):return float(Move.distance(p,target))*12.) if scored else Callable()
    var heuristic:Callable=func(p):return Move.distance(p,target)
    var before:Array=[];var after:Array=[]
    for mode in (["old","new"] if seed_index%2==0 else ["new","old"]):
     session.ai_cost_cache.clear();start=Time.get_ticks_usec()
     if mode=="old":before=OldPolicy.search(session,unit,[],goal,12.,archer,score,heuristic);sums.old_search+=Time.get_ticks_usec()-start
     else:after=Policy.search(session,unit,[],goal,12.,archer,score,heuristic);sums.new_search+=Time.get_ticks_usec()-start
    assert(before==after,"AI exact route differs seed "+str(seed_index));cases+=1
 print("PATHFINDING_PARITY_PASS reachable=40 searches=",cases," timings_us=",JSON.stringify(sums))
 quit()
