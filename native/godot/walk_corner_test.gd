extends SceneTree
const W=preload("res://walk_presentation.gd")
func _initialize():
 var u={"id":"orc","height":1.0,"x":0,"y":0,"alive":true}
 var field={"radius":20,"blocked":[],"edges":[],"depths":{"0,0":0.3}}
 var path=[Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(2,1),Vector2i(3,1),Vector2i(4,1)]
 var curves=W.prepare(field,[u],u,path)
 assert(curves.size()==path.size()-1)
 assert(curves[0][3]==Vector2(1,0),"Wet checkpoint moved")
 assert(curves[2][3].distance_to(Vector2(path[3]))>0.1,"Wet step flattened distant dry turn")
 for i in range(1,curves.size()):assert(curves[i-1][3].distance_to(curves[i][0])<0.00001)
 var actual=W.world(Vector2(1.85,0.2))
 var resumed=W.anchored(curves[2],actual)
 assert(W.world(resumed[0]).distance_to(actual)<0.00001,"Fallback snapped to center")
 assert((resumed[1]-resumed[0]).is_equal_approx(curves[2][1]-curves[2][0]),"Reanchor changed initial tangent")
 print("WALK_CORNER_PASS mixed wet/dry route, off-center corners, continuous joins and reanchor")
 quit()
