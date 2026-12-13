extends Node
func _ready():call_deferred("run")
func check(value:bool,message:String)->bool:
 if not value:push_error(message);get_tree().quit(1)
 return value
func run():
 var app=load("res://app.tscn").instantiate();add_child(app);await get_tree().process_frame
 var expected:int=Viewport.MSAA_8X
 for cycle in 2:
  app.launch_encounter();app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await get_tree().process_frame
  var viewport=app.preview.get_viewport()
  var button=app.find_child("CombatMSAA",true,false)
  if not check(button!=null and not viewport.use_taa and viewport.msaa_3d==expected,"Initial combat AA mismatch"):return
  if not check(not app.find_children("*","Control",true,false).any(func(n):return n.get_script()!=null and n.get_script().resource_path=="res://world_snow_gauge.gd"),"Snow gauge still present"):return
  for i in 4:
   button.pressed.emit()
   expected={Viewport.MSAA_2X:Viewport.MSAA_4X,Viewport.MSAA_4X:Viewport.MSAA_8X,Viewport.MSAA_8X:Viewport.MSAA_2X}[expected]
   await get_tree().process_frame
   if not check(not viewport.use_taa and viewport.msaa_3d==expected,"MSAA toggle failed"):return
   if not check(button.text=={Viewport.MSAA_2X:"MSAA: 2x",Viewport.MSAA_4X:"MSAA: 4x",Viewport.MSAA_8X:"MSAA: 8x"}[expected],"AA label mismatch"):return
  app.show_setup();await get_tree().process_frame
 print("COMBAT_MSAA_PASS 2x/4x/8x toggling, TAA off, label, preference across encounters, gauge removed")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
