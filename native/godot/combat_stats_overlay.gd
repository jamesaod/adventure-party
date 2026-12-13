extends Control
## Read-only diagnostics. Timings overlap: never sum process and render timings.
const CAPACITY := 120
const Profiler=preload("res://combat_profiler.gd")
var cpu_details:Array=[]
var gpu_targets:Array=[]
var gpu_sums:Dictionary={}
var gpu_details:Array=[]
var gpu_frames:=0
var frame_p50:=0.0
var frame_max:=0.0
var slowest:Array=[]
var copied:=false
func collect_viewports(node:Node)->void:
 if node is SubViewport:
  gpu_targets.append(node)
  RenderingServer.viewport_set_measure_render_time(node.get_viewport_rid(),held)
 for child in node.get_children():collect_viewports(child)
func report()->String:
 var result:="F2 PERFORMANCE | "+Time.get_datetime_string_from_system()+"\n"
 result+="GPU: "+RenderingServer.get_video_adapter_name()+" | viewport "+str(world.size)+" | MSAA "+str(world.msaa_3d)+"\n"
 result+="Frame p50/p95/max: %.2f / %.2f / %.2f ms\n"%[frame_p50,frame_p95,frame_max]
 result+="Engine frame/process/physics/setup/render CPU/UI CPU/GPU/UI GPU/outline CPU/GPU ms: "+str(averages)+"\n"
 result+="CPU scopes (inclusive; overlap, do not sum):\n"
 for row in cpu_details:result+="%s: %.3f ms/frame | max %.3f | calls/frame %.2f\n"%[row.label,row.ms,row.max,row.calls]
 result+="GPU viewports (not object categories; may overlap):\n"
 for row in gpu_details:result+="%s: %.3f ms GPU / %.3f ms CPU\n"%[row.label,row.gpu,row.cpu]
 var snow=get_tree().get_first_node_in_group("native_snow")
 if is_instance_valid(snow):result+="Snow last job: "+JSON.stringify(snow.last_stats)+"\n"
 var rid:=world.get_viewport_rid()
 result+="Visible draws / primitives / shadow draws: %d / %d / %d\n"%[RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]
 result+="GPU allocation MiB: %.1f | textures %.1f | buffers %.1f\n"%[Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0,Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)/1048576.0]
 result+="Slowest frame metrics: "+str(slowest)+"\n"
 return result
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
 process_priority=100000

func set_held(value: bool) -> void:
 if held==value:return
 held=value;visible=value
 Profiler.reset(value);cpu_details.clear();gpu_details.clear();gpu_sums.clear();gpu_frames=0;copied=false;slowest=[]
 for target in gpu_targets:
  if is_instance_valid(target):RenderingServer.viewport_set_measure_render_time(target.get_viewport_rid(),false)
 gpu_targets.clear()
 if value:collect_viewports(get_tree().root)
 if is_instance_valid(world):RenderingServer.viewport_set_measure_render_time(world.get_viewport_rid(),value)
 RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),value)
 if not is_instance_valid(outline_world) and is_instance_valid(world):outline_world=world.find_child("UnitSilhouetteViewport",true,false)
 if is_instance_valid(outline_world):RenderingServer.viewport_set_measure_render_time(outline_world.get_viewport_rid(),value)
 if not is_instance_valid(cover_world) and is_instance_valid(world):cover_world=world.find_child("OutlineCoverViewport",true,false)
 if is_instance_valid(cover_world):RenderingServer.viewport_set_measure_render_time(cover_world.get_viewport_rid(),value)
 samples.clear();averages.clear();cursor=0;refresh=0;warmup=3
 queue_redraw()

func _input(event:InputEvent)->void:
 if held and event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.keycode==KEY_C:
  DisplayServer.clipboard_set(report());copied=true;queue_redraw();get_viewport().set_input_as_handled();return
 if event is InputEventKey and event.physical_keycode==KEY_F2 and event.pressed and not event.echo:
  set_held(not held)
  get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
 if held:
  Profiler.frame()
  sample_frame(delta)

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
 if slowest.is_empty() or row[0]>slowest[0]:slowest=Array(row)
 gpu_frames+=1
 for target in gpu_targets:
  if not is_instance_valid(target):continue
  var key:String=str(target.get_path())
  if not gpu_sums.has(key):gpu_sums[key]={"label":("Battlefield" if target==world else str(target.get_parent().name)+" / "+str(target.name) if str(target.name).begins_with("@") else str(target.name)),"gpu":0.0,"cpu":0.0}
  gpu_sums[key].gpu+=RenderingServer.viewport_get_measured_render_time_gpu(target.get_viewport_rid())
  gpu_sums[key].cpu+=RenderingServer.viewport_get_measured_render_time_cpu(target.get_viewport_rid())
 if samples.size()<CAPACITY:samples.append(row)
 else:samples[cursor]=row
 cursor=(cursor+1)%CAPACITY
 refresh+=delta
 if refresh<0.25:return
 cpu_details=Profiler.snapshot()
 gpu_details=gpu_sums.values()
 for item in gpu_details:item.gpu/=maxi(1,gpu_frames);item.cpu/=maxi(1,gpu_frames)
 gpu_details.sort_custom(func(a,b):return a.gpu>b.gpu)
 gpu_sums={};gpu_frames=0
 refresh=0;averages.resize(row.size());averages.fill(0)
 var frames:=PackedFloat64Array()
 for sample in samples:
  frames.append(sample[0])
  for i in sample.size():averages[i]+=sample[i]/samples.size()
 frames.sort();frame_p95=frames[mini(frames.size()-1,int(ceil(frames.size()*0.95))-1)]
 frame_p50=frames[frames.size()/2];frame_max=frames[-1]
 queue_redraw()

func _exit_tree() -> void:
 if held:Profiler.reset(false)
 for target in gpu_targets:
  if is_instance_valid(target):RenderingServer.viewport_set_measure_render_time(target.get_viewport_rid(),false)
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
 var scale_factor:=minf(1.0,minf((size.x-16)/720.0,(size.y-48)/735.0))
 if scale_factor<=0:return
 draw_set_transform(Vector2(maxf(8,(size.x-720*scale_factor)*0.5),36),0,Vector2.ONE*scale_factor)
 draw_rect(Rect2(0,0,354,735),Color(0.02,0.04,0.06,0.94))
 draw_rect(Rect2(362,0,358,735),Color(0.02,0.04,0.06,0.94))
 text_at("CPU / FRAME - rolling average",12,25,Color("73d7ed"))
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
 text_at("CPU static allocations: %.1f MiB"%(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0) if Performance.get_monitor(Performance.MEMORY_STATIC)>0 else "CPU allocations: unavailable in this build",374,269,Color("d7e5e8"),12)
 text_at("Memory is engine-wide, not process RAM.",374,291,Color("a1adb8"),12)
 text_at("Visible counts exclude shadow passes.",374,315,Color("a1adb8"),12)
 text_at("Last %d frames; refresh 4 times/sec"%samples.size(),374,338,Color("a1adb8"),12)

 # Ranked subsystem detail: native equivalents of the browser's CPU categories.
 text_at("CPU SUBSYSTEMS - inclusive ms/frame",12,375,Color("73d7ed"),12)
 for i in mini(16,cpu_details.size()):
  var item:Dictionary=cpu_details[i];var y:=397+i*18
  text_at(str(item.label).left(29),12,y,Color("d7e5e8"),11)
  text_at("%6.2f"%item.ms,252,y,Color("77bce8"),12)
  text_at("%3.0fx"%item.calls,307,y,Color("a1adb8"),10)
 text_at("p50/p95/max %.1f / %.1f / %.1f ms"%[frame_p50,frame_p95,frame_max],12,707,Color("a1adb8"),11)
 text_at("Ctrl+C copies report"+(" - COPIED" if copied else ""),12,727,Color("73d7ed"),12)
 text_at("GPU VIEWPORTS - measured elapsed",374,375,Color("a8d68b"),12)
 for i in mini(7,gpu_details.size()):
  var item:Dictionary=gpu_details[i]
  text_at(str(item.label).left(29),374,397+i*18,Color("d7e5e8"),11)
  text_at("%6.2f ms"%item.gpu,626,397+i*18,Color("a8d68b"),12)
 text_at("Per-object GPU times unavailable here.",374,535,Color("a1adb8"),11)
 var shadows:=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
 text_at("Shadow draws: %d | objects: %d"%[shadows,Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)],374,558,Color("d7e5e8"),12)
 var compilations:=0.0
 for monitor in [Performance.PIPELINE_COMPILATIONS_CANVAS,Performance.PIPELINE_COMPILATIONS_MESH,Performance.PIPELINE_COMPILATIONS_SURFACE,Performance.PIPELINE_COMPILATIONS_DRAW,Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:compilations+=Performance.get_monitor(monitor)
 text_at("Pipeline compilations (total): %.0f"%compilations,374,580,Color("d7e5e8"),12)
 if is_instance_valid(snow):
  var info:Dictionary=snow.last_stats
  text_at("Snow worker: %.2f ms/job"%info.get("worker_ms",0.0),374,607,Color("c3e8ff"),12)
  text_at("Mirror / apply: %.2f / %.2f ms"%[info.get("mirror_ms",0.0),info.get("apply_ms",0.0)],374,628,Color("c3e8ff"),12)
  text_at("Upload: %.1f KiB | flakes: %d"%[info.get("upload_bytes",0)/1024.0,info.get("flakes",0)],374,649,Color("c3e8ff"),12)
 text_at("Profiling only while F2 is open.",374,707,Color("a1adb8"),12)
 text_at("Frame time includes waits; scopes overlap.",374,727,Color("a1adb8"),11)
