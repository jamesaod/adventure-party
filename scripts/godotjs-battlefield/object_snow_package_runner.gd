extends Node
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();add_child(app)
 for cycle in 2:
  app.launch_encounter(true);app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await get_tree().process_frame
  var v=app.preview;v.ai.enabled=false
  while not v.outdoor_view.snow_system.ready_field:await get_tree().process_frame
  assert(not OS.get_cmdline_user_args().has("--snow-baseline-trial"))
  assert(v.outdoor_view.snow_system.gpu_trial!=null)
  assert(v.outdoor_view.snow_system.gpu_trial.get_script().resource_path=="res://snow_baseline_owner.gd")
  assert(app.find_child("WorldSnowGauge",true,false)!=null or app.find_children("*","Control",true,false).any(func(n):return n.get_script()!=null and n.get_script().resource_path=="res://world_snow_gauge.gd"))
  v.outdoor_view.set_season("Winter");v.outdoor_view.snow_system.paused=true
  v.outdoor_view.snow_system.command("depth",.5)
  await get_tree().create_timer(.5).timeout
  assert(absf(float(v.outdoor_view.snow_system.gpu_trial.stats.baseline_inches)-3.)<.01)
  var objects=v.outdoor_view.object_snow;var dose:float=objects.total_dose()
  for i in [0,1,0,1]:
   objects.select(i);await get_tree().create_timer(.1).timeout
   assert(is_equal_approx(dose,objects.total_dose()))
   for record in objects.records.values():
    if is_instance_valid(record.mesh):assert(record.mesh.visible and record.mesh.mesh!=null)
  app.show_setup();await get_tree().process_frame;await get_tree().process_frame
 print("OBJECT_SNOW_PACKAGED_TRANSITIONS_PASS")
 get_node("/root/EvaluationShutdown").shutdown()
