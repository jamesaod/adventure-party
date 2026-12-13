extends Node
const Profiler=preload("res://combat_profiler.gd")
class EndProbe extends Node:
 var capture
 func _process(_delta):capture.node_end=Time.get_ticks_usec()
var view
var hud
var recording:=false
var phase:="warmup"
var start:int=0
var node_end:int=0
var current:Dictionary={}
var rows:Array=[]
func _ready():call_deferred("run")
func frame_begin():
 var now:=Time.get_ticks_usec()
 if recording and not current.is_empty():
  current.frame_ms=(now-start)/1000.;rows.append(current)
  if current.frame_ms>60.:print("FRAME_SPIKE ",JSON.stringify(current))
 start=now;current={}
func pre_draw():
 if not recording:return
 var now:=Time.get_ticks_usec()
 var actor_actions:Dictionary={}
 for actor in view.actors:actor_actions[actor.action]=actor_actions.get(actor.action,0)+1
 current={"phase":phase,"frame":Engine.get_process_frames(),"scene_callbacks_ms":maxf(0.,(node_end-start)/1000.),"before_draw_ms":(now-start)/1000.,"frame_setup_ms":RenderingServer.get_frame_setup_time_cpu(),"world_render_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport().get_viewport_rid()),"world_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport().get_viewport_rid()),"scope_ms":{},"actions":actor_actions,"selected":view.controller.selected_id,"busy":view.controller.busy}
 for key in Profiler.current:current.scope_ms[key]=Profiler.current[key].ms
 Profiler.current.clear()
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
 app.draft.combat_seed=549102
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false
 hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 RenderingServer.viewport_set_measure_render_time(view.get_viewport().get_viewport_rid(),true)
 var end:=EndProbe.new();end.capture=self;end.process_priority=100000;get_tree().root.add_child(end)
 get_tree().process_frame.connect(frame_begin)
 RenderingServer.frame_pre_draw.connect(pre_draw)
 for i in 180:await get_tree().process_frame
 print("CAPTURE_METADATA ",JSON.stringify({"viewport":str(view.get_viewport().size),"gpu":RenderingServer.get_video_adapter_name(),"msaa":view.get_viewport().msaa_3d,"reference_lighting":view.lighting.meadow_reference,"render_thread_model":ProjectSettings.get_setting("rendering/driver/threads/thread_model",-1),"seed":549102}))
 Profiler.reset(true);recording=true;phase="idle"
 print("CAPTURE_PHASE idle")
 await get_tree().create_timer(5.).timeout
 phase="combat";print("CAPTURE_PHASE combat")
 view.start_combat();view.ai.enabled=true
 for unit in view.controller.state.units:
  if unit.team=="friendly":view.ai.quick_units[unit.id]=true
 view.refresh();view.ai.schedule()
 await get_tree().create_timer(60.).timeout
 recording=false;Profiler.reset(false);view.ai.enabled=false
 var file:=FileAccess.open("user://frame-accounting-24-102.json",FileAccess.WRITE);file.store_string(JSON.stringify(rows));file.close()
 print("FRAME_ACCOUNTING_PASS frames=",rows.size()," phase=",view.controller.state.phase)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
