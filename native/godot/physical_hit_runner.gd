extends Node
func _ready():call_deferred("run")
func frame():
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func settle():
 for i in 25:await frame()
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual();view.combat_camera.set_process(false)
 await settle()
 var elf=OS.get_cmdline_user_args().has("--elf-matte-test")
 var prefix="wood-elf-archer" if elf else "orc-warrior"
 var actor=view.views.values()[0]
 for candidate in view.views.values():
  if str(candidate.definition.get("id")).begins_with(prefix):
   actor=candidate
   break
 if not str(actor.definition.get("id")).begins_with(prefix):push_error("Missing "+prefix)
 var cam=view.camera
 var center=actor.position+Vector3.UP*.45
 cam.size=3.6
 cam.position=center+Vector3(0,14,12)
 cam.look_at(center)
 view.combat_camera.shadow_fit.update(cam)
 await settle()
 for cue in ["bow-shield","bow-miss","bow-hit"]:
  view.audio.event("impact",cue,{"ranged":true,"shield_embedded":cue=="bow-shield","outcome":{"hit":cue=="bow-hit","killed":true}})
  if view.audio.played.is_empty() or view.audio.played.back().key!=cue:push_error("Wrong cue "+cue)
  else:print("Verified ",cue," seconds ",view.audio.streams[cue].get_length())
  view.audio.stop_all()
 var hits=preload("res://projectile_hits.gd")
 var rng=RandomNumberGenerator.new()
 rng.seed=12345
 var shield=actor.equipment.shield.root
 var contact=await hits.prepare_async(actor,Vector3.FORWARD,rng,cam,shield.global_position,get_tree())
 if contact.is_empty() or contact.bone<0 or contact.mesh==shield or shield.is_ancestor_of(contact.mesh):
  push_error("Shielded defender did not resolve a body hit")
 else:
  var arrow=preload("res://projectile_visual.gd").create()
  view.add_child(arrow)
  hits.embed(actor,arrow,contact,Vector3.FORWARD)
  print("Arrow attached to body bone ",arrow.get_parent().bone_idx)
 var source=view.views.find_key(actor)
 var victim=view.views.keys().filter(func(k):return k!=source)[0]
 var outcome={"target_id":source,"hit":false,"damage":0,"killed":false}
 var count=view.get_child_count()
 view.impact_event("trial-miss",outcome,false,victim)
 if view.get_child_count()!=count:push_error("Unexpected miss effect")
 outcome.hit=true
 outcome.damage=1
 view.impact_event("trial-hit",outcome,false,victim)
 var flash=view.get_child(-1)
 if flash is Sprite3D:
  await frame()
  view.get_viewport().get_texture().get_image().save_png("user://physical-hit.png")
  await get_tree().create_timer(.55).timeout
  print("Physical impact cleared ",not is_instance_valid(flash))
 else:push_error("Missing impact")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
