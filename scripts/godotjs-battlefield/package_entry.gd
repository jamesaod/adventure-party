extends Node
func _ready():
 var path:=""
 var tests:={"--combat-msaa-test":"combat_msaa_runner.gd","--grass-trails-test":"grass_trails_runner.gd","--stream-sediment-test":"stream_sediment_runner.gd","--mud-footprints-test":"mud_footprints_runner.gd","--grass-shapes-test":"grass_shapes_runner.gd","--action-blend-test":"action_blend_runner.gd","--turn-legs-test":"turn_legs_runner.gd","--terrain-contours-test":"terrain_contours_package_runner.gd","--mob-graph-behavior-test":"mob_graph_behavior_runner.gd","--mob-graph-live-preview-test":"mob_graph_live_preview_runner.gd","--mob-graph-characteristics-test":"mob_graph_characteristics_runner.gd","--mob-graph-identity-test":"mob_graph_identity_runner.gd","--mob-graph-inventory-test":"mob_graph_inventory_runner.gd","--mob-graph-tools-test":"mob_graph_tools_runner.gd","--mob-graph-test":"mob_graph_runner.gd","--workshop-kevin-stall-test":"workshop_kevin_stall_runner.gd","--workshop-playback-test":"workshop_playback_runner.gd","--forest-evaluation":"forest_evaluation_runner.gd","--blood-timing-smoke":"blood_timing_runner.gd","--blood-render-smoke":"blood_render_runner.gd","--weapon-particles-smoke":"weapon_particles_runner.gd","--blood-splash-smoke":"blood_splash_runner.gd","--combat-particles-smoke":"particle_gameplay_runner.gd","--object-snow-smoke":"object_snow_package_runner.gd","--snow-methods-smoke":"snow_methods_package_runner.gd","--snow-baseline-test":"snow_baseline_test_runner.gd","--gpu-snow-authority-test":"snow_gpu_authority_test_runner.gd","--authored-ai-test":"authored_ai_test_runner.gd","--animation-variant-test":"animation_variant_test_runner.gd","--window-mode-test":"window_mode_test_runner.gd","--workshop-fitting-test":"workshop_fitting_test_runner.gd","--workshop-ui-test":"workshop_ui_test_runner.gd","--evaluation-combat-camera":"combat_camera_test_runner.gd","--evaluation-cold-complete":"snow_cold_complete_test_runner.gd","--evaluation-transitions":"snow_js_transition_runner.gd","--evaluation-cold-cancel":"snow_cold_cancel_test_runner.gd","--evaluation-sustained":"snow_js_sustained_test_runner.gd","--evaluation-busy-quit":"snow_busy_quit_test_runner.gd"}
 for flag in tests:
  if OS.get_cmdline_user_args().has(flag):path="res://"+tests[flag];break
 if not path.is_empty():
  var runner=load(path).new();add_child(runner)
 else:
  var app=load("res://app.tscn").instantiate();add_child(app)
  if OS.get_cmdline_user_args().has("--mob-graph"):app.call_deferred("show_mob_graph")
  if OS.get_cmdline_user_args().has("--snow-methods"):
   app.launch_encounter(true);app.preview.ai_enabled=false
