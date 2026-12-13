extends Node
class Probe extends Node:
 var owner_test
 var begin:=false
 func _process(_delta):
  if begin:owner_test.started=Time.get_ticks_usec()
  elif owner_test.recording:owner_test.samples.append((Time.get_ticks_usec()-owner_test.started)/1000.)
var started:int=0
var recording:=false
var samples:Array=[]
var results:Array=[]
func _ready():call_deferred("run")
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual();view.lighting.set_meadow_reference(false)
 var hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 var snow=view.outdoor_view.snow_system
 while not snow.ready_field:await get_tree().process_frame
 for first in [true,false]:
  var probe:=Probe.new();probe.owner_test=self;probe.begin=first;probe.process_priority=-100000 if first else 100000;get_tree().root.add_child(probe)
 for repeat in 2:
  var order:Array=["Normal","Rain","Snow","Cloudy"] if repeat==0 else ["Cloudy","Snow","Rain","Normal"]
  for condition in order:
   recording=false;snow.intensity=0.;snow.command("clear")
   view.outdoor_view.set_rain(0.);hud.rain_overlay.intensity=0.
   view.outdoor_view.rain_state.wet=0.;view.outdoor_view.rain_state.water=0.;view.outdoor_view.rain_state.credit=.25
   view.lighting.set_conditions(12.,0. if condition=="Normal" else 1.)
   if condition=="Rain":view.outdoor_view.set_rain(1.);hud.rain_overlay.intensity=1.
   if condition=="Snow":snow.command("depth",.5);snow.intensity=1.
   for i in view.actors.size():view.actors[i].clock=i*.137
   for i in 120:await get_tree().process_frame
   samples.clear();recording=true
   while samples.size()<300:await get_tree().process_frame
   recording=false
   var ordered:Array=samples.duplicate();ordered.sort();var mean:=0.
   for value in samples:mean+=value/samples.size()
   var row:={"condition":condition,"repeat":repeat,"samples":samples.size(),"mean_ms":mean,"median_ms":ordered[ordered.size()/2],"p95_ms":ordered[int(ordered.size()*.95)]}
   results.append(row);print("WEATHER_CPU ",JSON.stringify(row))
 var file:=FileAccess.open("user://weather-cpu-24-102.json",FileAccess.WRITE);file.store_string(JSON.stringify(results,"  "));file.close()
 print("WEATHER_CPU_PASS viewport=",view.get_viewport().size," samples=",results.size()*300)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
