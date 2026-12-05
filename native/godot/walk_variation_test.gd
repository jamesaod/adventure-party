extends SceneTree
const W=preload("res://walk_presentation.gd")
func _initialize():
 var path:Array=[]
 for i in 13:path.append(Vector2i(i,0))
 var field={"radius":30,"blocked":["3,1","5,-1","7,1"],"edges":["4,0:4,1"],"depths":{}}
 var signatures:Dictionary={};var deviations:=0.;var started:=Time.get_ticks_usec()
 for id in 64:
  var unit={"id":"unit-"+str(id),"height":1.8,"x":0,"y":0,"alive":true}
  var curves=W.prepare(field,[unit],unit,path)
  assert(curves.size()==12)
  assert(curves==W.prepare(field,[unit],unit,path),"Variation is nondeterministic")
  assert(curves[0][0]==Vector2.ZERO and curves[-1][3]==Vector2(12,0))
  signatures[str(curves)]=true
  for i in curves.size():
   assert(W.clear(field,[unit],unit,curves[i]),"Path crossed collision geometry")
   if i>0:assert(curves[i-1][3].is_equal_approx(curves[i][0]))
   for j in 33:
    var p:=W.world(W.sample(curves[i],float(j)/32.))
    assert(absf(p.z)<.22*1.5,"Wander escaped bounded corridor")
    deviations+=absf(p.z)
 assert(signatures.size()>60 and deviations>1.,"Group still retraces identical centerlines")
 print("WALK_VARIATION_PASS distinct=",signatures.size()," deterministic; endpoints; obstacle sweep; bounds; ms=",(Time.get_ticks_usec()-started)/1000.)
 quit()
