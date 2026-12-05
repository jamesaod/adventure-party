extends Control
## Read-only diagnostics. Timings overlap: never sum process and render timings.
const CAPACITY := 120
var world: SubViewport
var outline_world:SubViewport
var cover_world:SubViewport
var held := false
var samples: Array[PackedFloat64Array] = []
var cursor := 0
var refresh := 0.0
var warmup := 0
var averages := PackedFloat64Array()
var frame_p95 := 0.0
var font := SystemFont.new()

func _ready() -> void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 z_index=10
 font.font_names=PackedStringArray(["Consolas","monospace"])
 visible=false

func set_held(value: bool) -> void:
 if held==value:return
 held=value;visible=value
 if is_instance_valid(world):RenderingServer.viewport_set_measure_render_time(world.get_viewport_rid(),value)
 RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),value)
 if not is_instance_valid(outline_world) and is_instance_valid(world):outline_world=world.find_child("UnitSilhouetteViewport",true,false)
 if is_instance_valid(outline_world):RenderingServer.viewport_set_measure_render_time(outline_world.get_viewport_rid(),value)
 if not is_instance_valid(cover_world) and is_instance_valid(world):cover_world=world.find_child("OutlineCoverViewport",true,false)
 if is_instance_valid(cover_world):RenderingServer.viewport_set_measure_render_time(cover_world.get_viewport_rid(),value)
 samples.clear();averages.clear();cursor=0;refresh=0;warmup=3
 queue_redraw()

func _input(event:InputEvent)->void:
 if event is InputEventKey and event.physical_keycode==KEY_F2 and event.pressed and not event.echo:
  set_held(not held)
  get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
 if held:sample_frame(delta)

func outline_time(gpu:bool)->float:
 var total:=0.0
 for target in [outline_world,cover_world]:
  if is_instance_valid(target):
   total+=RenderingServer.viewport_get_measured_render_time_gpu(target.get_viewport_rid()) if gpu else RenderingServer.viewport_get_measured_render_time_cpu(target.get_viewport_rid())
 return total

func sample_frame(delta: float) -> void:
 if not is_instance_valid(world):return
 if warmup>0:warmup-=1;return
 var rid:=world.get_viewport_rid()
 var screen:=get_viewport().get_viewport_rid()
 var row:=PackedFloat64Array([delta*1000.0,
  Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,
  Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
  RenderingServer.get_frame_setup_time_cpu(),
  RenderingServer.viewport_get_measured_render_time_cpu(rid),
  RenderingServer.viewport_get_measured_render_time_cpu(screen),
  RenderingServer.viewport_get_measured_render_time_gpu(rid),
  RenderingServer.viewport_get_measured_render_time_gpu(screen),
  outline_time(false),
  outline_time(true)])
 if samples.size()<CAPACITY:samples.append(row)
 else:samples[cursor]=row
 cursor=(cursor+1)%CAPACITY
 refresh+=delta
 if refresh<0.25:return
 refresh=0;averages.resize(row.size());averages.fill(0)
 var frames:=PackedFloat64Array()
 for sample in samples:
  frames.append(sample[0])
  for i in sample.size():averages[i]+=sample[i]/samples.size()
 frames.sort();frame_p95=frames[mini(frames.size()-1,int(ceil(frames.size()*0.95))-1)]
 queue_redraw()

func _exit_tree() -> void:
 if held:
  if is_instance_valid(cover_world):RenderingServer.viewport_set_measure_render_time(cover_world.get_viewport_rid(),false)
  if is_instance_valid(outline_world):RenderingServer.viewport_set_measure_render_time(outline_world.get_viewport_rid(),false)
  if is_instance_valid(world):RenderingServer.viewport_set_measure_render_time(world.get_viewport_rid(),false)
  RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),false)

func text_at(value: String,x: float,y: float,color:=Color("d7e5e8"),font_size:=14) -> void:
 draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func metric(title: String,value: float,x: float,y: float,color: Color) -> void:
 text_at(title,x,y)
 draw_rect(Rect2(x+160,y-11,90,10),Color("27313b"))
 draw_rect(Rect2(x+160,y-11,90*clampf(value/16.667,0,1),10),color)
 text_at("%6.2f ms"%value,x+256,y)

func _draw() -> void:
 # Draw in a fixed diagnostic coordinate space, scaled to fit; never resize combat.
 var scale_factor:=minf(1.0,minf((size.x-16)/720.0,(size.y-48)/355.0))
 if scale_factor<=0:return
 draw_set_transform(Vector2(maxf(8,(size.x-720*scale_factor)*0.5),36),0,Vector2.ONE*scale_factor)
 draw_rect(Rect2(0,0,354,355),Color(0.02,0.04,0.06,0.94))
 draw_rect(Rect2(362,0,358,355),Color(0.02,0.04,0.06,0.94))
 text_at("CPU / FRAME — rolling average",12,25,Color("73d7ed"))
 text_at("GPU / RESOURCES",374,25,Color("73d7ed"))
 if averages.is_empty():
  text_at("Collecting timing samples...",12,55)
  return
 var titles:=["Frame interval","Process (engine)","Physics process","Render setup","Battlefield render","Window/UI render"]
 for i in titles.size():metric(titles[i],averages[i],12,57+i*27,Color("77bce8"))
 text_at("Frame p95: %.2f ms | FPS: %.0f"%[frame_p95,Engine.get_frames_per_second()],12,235)
 var snow=get_tree().get_first_node_in_group("native_snow")
 if is_instance_valid(snow):
  text_at("Snow worker/apply: %.2f / %.2f ms"%[snow.last_stats.get("worker_ms",0.0),snow.last_stats.get("apply_ms",0.0)],12,259,Color("a1adb8"),12)
 else:text_at("60 FPS budget: 16.67 ms",12,259)
 text_at("Elapsed times overlap; not CPU %.",12,291,Color("a1adb8"),13)
 text_at("Logical CPUs: %d (OS schedules threads)"%OS.get_processor_count(),12,315,Color("a1adb8"),12)
 text_at("F2 toggles this overlay",12,338,Color("a1adb8"),13)
 if averages[6]+averages[7]>0:
  metric("Battlefield GPU",averages[6],374,57,Color("a8d68b"))
  metric("Window/UI GPU",averages[7],374,84,Color("a8d68b"))
 else:text_at("GPU timing unavailable / waiting",374,57)
 text_at("Outline CPU/GPU: %.2f / %.2f ms"%[averages[8],averages[9]],374,108,Color("a8d68b"),12)
 var rid:=world.get_viewport_rid()
 var draws:=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
 var primitives:=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
 text_at("Battlefield visible draw calls: %d"%draws,374,125)
 text_at("Visible primitives: %d"%primitives,374,149)
 text_at("GPU allocations: %.1f MiB"%(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0),374,185)
 text_at("  Textures: %.1f MiB"%(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0),374,209)
 text_at("  Buffers:  %.1f MiB"%(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)/1048576.0),374,233)
 text_at("CPU static allocations: %.1f MiB"%(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0),374,269)
 text_at("Memory is engine-wide, not process RAM.",374,291,Color("a1adb8"),12)
 text_at("Visible counts exclude shadow passes.",374,315,Color("a1adb8"),12)
 text_at("Last %d frames; refresh 4 times/sec"%samples.size(),374,338,Color("a1adb8"),12)
