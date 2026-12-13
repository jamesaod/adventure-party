extends Node
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false
 var checked:=0
 for unit in view.controller.state.units:
  var actor=view.views[unit.id];unit.alive=false;view.begin_death(actor)
  var clip:Dictionary=actor.definition.assignments[actor.action_aliases.get("death","death")]
  var duration:float=(float(clip.end)-float(clip.start))/float(clip.get("speed",1.0))
  for fraction in [0.0,0.55,0.7,0.9,1.0]:
   actor.clock=duration*fraction;actor.sample()
   var endpoint:Vector3=actor.death_placement.start if fraction==0.0 else actor.death_placement.end
   var tilt:Quaternion=Quaternion.IDENTITY.slerp(actor.death_placement.get("tilt",Quaternion.IDENTITY),smoothstep(0.,1.,fraction))
   var expected:Quaternion=tilt*Quaternion(Vector3.UP,actor.death_placement.yaw+actor.death_placement.angle*(0.0 if fraction==0.0 else 1.0))
   if Vector2(actor.position.x,actor.position.z).distance_to(Vector2(endpoint.x,endpoint.z))>0.0001 or actor.quaternion.angle_to(expected)>0.001:
    push_error("Corpse relocation timing failed");get_tree().quit(1);return
   checked+=1
 print("CORPSE_EARLY_SETTLE_PASS ",checked," live actor samples: no initial snap, relocation complete at 55%, stable prone tail")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
