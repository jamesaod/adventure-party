extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var actors=view.views.values()
 var actor=actors[0];var other=actors[1]
 actor.paused=true;other.paused=true
 actor.set_action("bow");actor.clock=0.2;actor.sample()
 var other_clock=other.clock
 var H=preload("res://projectile_hits.gd");var V=preload("res://projectile_visual.gd")
 var random=RandomNumberGenerator.new();random.seed=12345
 var hit=await H.prepare_async(actor,Vector3.FORWARD,random,view.camera,actor.global_position,self)
 assert(not hit.is_empty() and hit.bone>=0,"Production body hit did not resolve a bone")
 var arrow=V.create();view.add_child(arrow)
 H.embed(actor,arrow,hit,Vector3.FORWARD)
 assert(actor.embedded_arrows.size()==1 and other.embedded_arrows.is_empty())
 await process_frame
 var local=arrow.transform
 var before=arrow.global_position
 actor.clock=0.5;actor.sample();await process_frame;await process_frame
 var expected=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(hit.bone)*local
 assert(arrow.global_transform.is_equal_approx(expected),"Arrow does not follow current bone")
 assert(arrow.global_position.distance_to(before)>0.00001,"Chosen production animation did not move hit bone")
 assert(other.clock==other_clock and other.embedded_arrows.is_empty(),"Other unit changed")
 var oldest=weakref(actor.embedded_arrows[0])
 for i in 8:
  var extra=V.create();view.add_child(extra);H.embed(actor,extra,hit,Vector3.FORWARD)
 await process_frame;await process_frame
 assert(actor.embedded_arrows.size()==8 and oldest.get_ref()==null,"Embedded arrow cap/eviction failed")
 var shield:=MeshInstance3D.new();shield.name="TestShield"
 var box:=BoxMesh.new();box.size=Vector3(3,3,0.1);shield.mesh=box
 actor.add_child(shield);shield.global_position=actor.global_position+Vector3(0,0.5,1)
 # The selection searches model descendants, as production equipment does.
 shield.reparent(actor.model,true)
 var shield_hit=await H.prepare_async(actor,Vector3.FORWARD,random,view.camera,actor.global_position,self)
 assert(shield_hit.get("mesh")==shield and shield_hit.bone==-1,"Front shield was not the first hit")
 var shield_arrow=V.create();view.add_child(shield_arrow);H.embed(actor,shield_arrow,shield_hit,Vector3.FORWARD)
 var shield_before=shield_arrow.global_position;shield.position.x+=0.25
 assert(shield_arrow.global_position.distance_to(shield_before)>0.01,"Shield arrow failed to follow shield")
 var owned=weakref(actor.embedded_arrows.back())
 print("PROJECTILE_HITS_GATE_PASS: production silhouette, bone follows pose, independent units, cap 8; prepare ms=",hit.preparation_ms,"; main snapshot ms=",hit.snapshot_ms)
 app.show_setup();await process_frame;await process_frame
 assert(owned.get_ref()==null,"Embedded arrow survived encounter teardown")
 quit()
