extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var Timing=preload("res://combat_timing.gd")
 var fixtures=JSON.parse_string(FileAccess.get_file_as_string("res://generated/timing-fixtures.json"))
 for item in fixtures:
  var result=Timing.attack(item.assignment,item.slot)
  assert(absf(result.windup*1000-item.expected.windupDurationMs)<0.00001)
  assert(absf(result.recovery*1000-item.expected.actionDurationMs)<0.00001)
 assert(absf(Timing.walk_seconds(1)-0.65)<0.000001)
 var catalog: Dictionary={}
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 for unit in manifest.units:catalog[unit.id]=unit
 preload("res://melee_command_test.gd").run(catalog)
 preload("res://ranged_test.gd").run(catalog)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var moves: Dictionary=view.controller.legal_moves()
 var unit=view.controller.selected()
 var destination: Variant=null
 for key in moves:
  var parts=String(key).split(",")
  var cell=Vector2i(int(parts[0]),int(parts[1]))
  if preload("res://movement_rules.gd").distance(Vector2i(unit.x,unit.y),cell)==1:destination=cell;break
 assert(destination!=null)
 for frame in 30:await process_frame
 var begin=Time.get_ticks_msec()
 await view.move_selected(destination)
 var duration=Time.get_ticks_msec()-begin
 assert(duration>=1200 and duration<2200,"Movement plus three idle transitions: %d"%duration)
 assert(not view.controller.busy)
 print("TIMING_GATE_PASS: browser attack fixtures, melee/ranged rules, native step ms=",duration)
 app.show_setup();await process_frame;quit()

