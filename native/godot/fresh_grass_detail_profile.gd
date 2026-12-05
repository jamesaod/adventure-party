extends SceneTree
const OUT="user://"
var app
var grass
var vp:RID
var controls:Array=[]
var snapshots:Array=[]
var gpu_samples:Array=[]
var submit_samples:Array=[]
var last_gpu_frame:int=-1
var clone_ready:=false
var results:Array=[]
var force_refresh:=false
var reupload:=false
func _initialize():call_deferred("run")
func clone_on_render_thread():
 var backend=grass.gpu
 var started=Time.get_ticks_usec()
 for tile in backend.tiles:
  var level=tile.levels[0]
  var count=backend.rd.buffer_get_data(level.command).decode_u32(4)
  var buffer=backend.rd.buffer_get_data(RenderingServer.multimesh_get_buffer_rd_rid(level.mm)).to_float32_array()
  var mm=RenderingServer.multimesh_create()
  RenderingServer.multimesh_allocate_data(mm,9216,RenderingServer.MULTIMESH_TRANSFORM_3D,false,true,false)
  RenderingServer.multimesh_set_mesh(mm,backend.meshes[0].get_rid())
  RenderingServer.multimesh_set_buffer(mm,buffer)
  RenderingServer.multimesh_set_visible_instances(mm,count)
  RenderingServer.multimesh_set_custom_aabb(mm,AABB(Vector3(tile.origin.x-3,-1,tile.origin.y-3),Vector3(10,5,10)))
  var instance=RenderingServer.instance_create()
  RenderingServer.instance_set_base(instance,mm)
  RenderingServer.instance_set_scenario(instance,grass.get_world_3d().scenario)
  RenderingServer.instance_geometry_set_material_override(instance,grass.material.get_rid())
  RenderingServer.instance_geometry_set_cast_shadows_setting(instance,RenderingServer.SHADOW_CASTING_SETTING_OFF)
  RenderingServer.instance_set_visible(instance,false)
  controls.append({"mm":mm,"instance":instance,"count":count})
  snapshots.append(buffer)
 print("CLONE_DIAGNOSTIC_READBACK_AND_SETUP_MS ",(Time.get_ticks_usec()-started)/1000.0)
 clone_ready=true
func control_visibility(on:bool):
 for c in controls:RenderingServer.instance_set_visible(c.instance,on)
func upload_controls():
 var started=Time.get_ticks_usec()
 for i in controls.size():RenderingServer.multimesh_set_buffer(controls[i].mm,snapshots[i])
 submit_samples.append((Time.get_ticks_usec()-started)/1000.0)
func read_compute():
 var rd=grass.gpu.rd
 var frame=rd.get_captured_timestamps_frame()
 if frame==last_gpu_frame:return
 last_gpu_frame=frame
 var begin:int=-1
 for i in rd.get_captured_timestamps_count():
  var name=rd.get_captured_timestamp_name(i)
  if name=="fresh_grass_begin":begin=rd.get_captured_timestamp_gpu_time(i)
  if name=="fresh_grass_end" and begin>=0:
   gpu_samples.append((rd.get_captured_timestamp_gpu_time(i)-begin)/1000000.0)
   submit_samples.append(grass.gpu.profile_submit_ms)
func stats(a:Array)->Dictionary:
 if a.is_empty():return {}
 var b=a.duplicate();b.sort()
 return {"median":b[b.size()/2],"p95":b[mini(b.size()-1,int(b.size()*0.95))],"samples":b.size()}
func sample(label:String,pass_index:int):
 for i in 100:
  if force_refresh:grass.last_state=-1
  if reupload:RenderingServer.call_on_render_thread(upload_controls)
  await process_frame
 gpu_samples.clear();submit_samples.clear();last_gpu_frame=-1
 var wall:Array=[];var cpu:Array=[];var gpu:Array=[];var process:Array=[]
 var last=Time.get_ticks_usec()
 for i in 300:
  if force_refresh:grass.last_state=-1
  if reupload:RenderingServer.call_on_render_thread(upload_controls)
  await process_frame
  var now=Time.get_ticks_usec();wall.append((now-last)/1000.0);last=now
  cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
  gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
  process.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
  if force_refresh:RenderingServer.call_on_render_thread(read_compute)
 var entry={"mode":label,"pass":pass_index,"wall_ms":stats(wall),"viewport_cpu_ms":stats(cpu),"viewport_gpu_ms":stats(gpu),"process_ms":stats(process),"compute_gpu_ms":stats(gpu_samples),"submit_cpu_ms":stats(submit_samples)}
 results.append(entry);print("PROFILE_RESULT ",JSON.stringify(entry))
func run():
 root.gui_disable_input=true;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 app.find_child("FreshGrassExample",true,false).pressed.emit()
 grass=app.preview.outdoor_view.get_node("Grass")
 while not grass.gpu.ready:await process_frame
 grass.frozen=true
 vp=app.preview.get_viewport().get_viewport_rid()
 RenderingServer.viewport_set_measure_render_time(vp,true)
 for i in 100:await process_frame
 RenderingServer.call_on_render_thread(clone_on_render_thread)
 while not clone_ready:await process_frame
 var total=0
 for c in controls:total+=c.count
 print("PROFILE_CONFIG blades=",total," viewport=",app.preview.get_viewport().get_visible_rect().size," camera_size=",app.preview.camera.size)
 await RenderingServer.frame_post_draw
 app.preview.get_viewport().get_texture().get_image().save_png(OUT+"grass-detail-baseline.png")
 for pass_index in 3:
  var order=["none","gpu_cached","gpu_low","gpu_half"] if pass_index%2==0 else ["gpu_half","gpu_low","gpu_cached","none"]
  for mode in order:
   force_refresh=false;reupload=false;grass.gpu.profile_enabled=false
   grass.visible=mode!="none"
   grass.density=0.5 if mode=="gpu_half" else 1.0
   grass.profile_lod_override=1 if mode=="gpu_low" else 0
   RenderingServer.call_on_render_thread(control_visibility.bind(mode in ["cpu_cached","cpu_reupload"]))
   force_refresh=mode=="gpu_regenerate";reupload=mode=="cpu_reupload"
   grass.gpu.profile_enabled=force_refresh
   await sample(mode,pass_index)
   if mode=="cpu_cached" and pass_index==0:
    await RenderingServer.frame_post_draw
    app.preview.get_viewport().get_texture().get_image().save_png(OUT+"grass-profile-cpu.png")
 var file=FileAccess.open(OUT+"grass-detail-cost-results.json",FileAccess.WRITE)
 file.store_string(JSON.stringify({"blades":total,"viewport":str(app.preview.get_viewport().get_visible_rect().size),"results":results},"  "));file.close()
 RenderingServer.call_on_render_thread(func():
  for c in controls:RenderingServer.free_rid(c.instance);RenderingServer.free_rid(c.mm))
 for i in 5:await process_frame
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()
