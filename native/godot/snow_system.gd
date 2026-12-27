extends Node3D
## One persistent worker, one mailbox, no scene/GPU access from the worker.
const SIZE=4096
const LIMIT=98304
const FLAKES_PER_SECOND=10500
var gpu_trial:RefCounted
var uses_gpu_authority:=false
var uses_baseline:=false
var gpu_flake_credit:=0.0
var gpu_rng:=RandomNumberGenerator.new()
var thread:=Thread.new()
var mutex:=Mutex.new()
var wake:=Semaphore.new()
var pending:Dictionary={}
var result:Dictionary={}
var stopping:=false
var busy:=false
var epoch:=0
var commands:Array=[]
var depth_offset:=0.0
var branch_snow_metres:=0.0
func branch_depth()->float:
 if gpu_trial!=null and gpu_trial.stats.has("baseline_inches"):return float(gpu_trial.stats.baseline_inches)*.0254
 return branch_snow_metres

var constraint_texture:ImageTexture
var intensity:=0.0
var paused:=false
var show_flakes:=true
var snowfall_style:=2
func set_snowfall_style(value:int)->void:
 snowfall_style=clampi(value,0,3)
 if is_instance_valid(flakes):flakes.material_override.set_shader_parameter("snowfall_style",snowfall_style)

var texture:Texture2D
var gpu_field:RefCounted
var flakes:MultiMeshInstance3D
var cursor:=0
var clock:=0.0
var credit:=0.0
var earned_snow:=0.0
var ready_field:=false
var setup_ms:=0.0
var setup_cached:=false
var setup_started:=0
var last_stats:Dictionary={}
var corpse_sent:Dictionary={}
var contact_queue:Array=[]
var shelter_cache:Array=[]
var shelter_season:String=""
var kernel=preload("res://snow_kernel.gd").new()
func prepare(field:Dictionary)->void:
 setup_started=Time.get_ticks_usec()
 add_to_group("native_snow")
 uses_baseline=preload("res://snow_backend.gd").baseline_enabled()
 uses_gpu_authority=uses_baseline or OS.get_cmdline_user_args().has("--snow-gpu-authority-trial")
 var blank:=Image.create(1,1,false,Image.FORMAT_RGBA8);blank.fill(Color(0,0,0,0))
 constraint_texture=ImageTexture.create_from_image(blank)
 texture=constraint_texture
 if not uses_gpu_authority:
  gpu_field=preload("res://snow_gpu_field.gd").new()
  gpu_field.prepare(SIZE);texture=gpu_field.texture
 RenderingServer.global_shader_parameter_set("ground_snow",texture)
 RenderingServer.global_shader_parameter_set("snow_track_bank",constraint_texture if gpu_field==null else gpu_field.bank.texture)
 RenderingServer.global_shader_parameter_set("snow_constraints",constraint_texture)
 flakes=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
 var quad:=QuadMesh.new();quad.size=Vector2(0.025,0.025);mm.mesh=quad;mm.instance_count=LIMIT;mm.visible_instance_count=0;flakes.multimesh=mm
 var material:=ShaderMaterial.new();material.shader=load("res://snow_flake.gdshader");material.render_priority=5;flakes.material_override=material;flakes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;flakes.extra_cull_margin=8;add_child(flakes)
 var grid:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-grid.json"))
 var b:Array=grid.bounds
 var bounds:=Vector4(b[0],b[1],b[2],b[3])
 if gpu_field!=null:gpu_field.bank.extent=Vector2(bounds.z,bounds.w)
 RenderingServer.global_shader_parameter_set("snow_bounds",bounds)
 var r:Dictionary=field.render_bounds
 var config:Dictionary={"size":SIZE,"bounds":bounds,"rect":Rect2(r.left,r.top,r.right-r.left,r.bottom-r.top),"trees":tree_shelters(),"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))}
 var error:=thread.start(worker_loop)
 if error!=OK:
  push_error("Snow worker failed to start: %s"%error);set_process(false);return
 var crossing=preload("res://outdoor_field.gd").bridge
 if crossing!=null and field.get("id")=="outdoor-field":
  config.deck=crossing.stations.duplicate()
  config.deck_width=crossing.HALF_WIDTH
  config.deck_revision=3
 submit({"config":config,"epoch":epoch})
func worker_loop()->void:
 if OS.get_cmdline_user_args().has("--snow-v8"):
  kernel.v8_bridge=preload("res://snow_v8_bridge.gd").new()
 while true:
  wake.wait();mutex.lock()
  if stopping:mutex.unlock();break
  var job:=pending;pending={};mutex.unlock()
  var cache_path:=""
  var cached:=false
  if job.has("config"):
   var signature:String=FileAccess.get_file_as_string("res://snow_kernel.gd").sha256_text()+JSON.stringify(job.config)
   for file in ["snow-stream.bin","snow-wear.bin","snow-limit.bin","snow-brushes.json"]:
    signature+=str(FileAccess.get_modified_time("res://generated/outdoor/"+file))
   cache_path="user://snow-init-"+signature.sha256_text()+".bin"
   if FileAccess.file_exists(cache_path) and not OS.get_cmdline_user_args().has("--snow-cold-start"):
    var saved=FileAccess.open_compressed(cache_path,FileAccess.READ)
    if saved:
     var snapshot=saved.get_var()
     if snapshot is Dictionary and snapshot.get("size",0)==SIZE:
      for key in snapshot:kernel.set(key,snapshot[key])
      kernel.rng.seed=8276;kernel.constraints_dirty=false;cached=true;job.erase("config")
   if not cached:
    job.config.stream=FileAccess.get_file_as_bytes("res://generated/outdoor/snow-stream.bin").to_float32_array()
    job.config.wear=FileAccess.get_file_as_bytes("res://generated/outdoor/snow-wear.bin")
    job.config.shore=FileAccess.get_file_as_bytes("res://generated/outdoor/snow-limit.bin").to_float32_array()
  var answer:Dictionary=kernel.execute(job);answer.epoch=job.epoch
  if cached:answer.constraints=kernel.constraints.duplicate();answer.exposure=kernel.exposure;answer.shelter_key=kernel.shelter_key
  if not cache_path.is_empty():
   answer.setup_cached=cached
   if not cached:
    var snapshot:Dictionary={}
    for key in ["size","bounds","coats","eligible","base_allowed","limits","depths","heights","missing","rows","missing_counts","stride","eligible_spans","exposure","shelter_key","brushes","brush_points","brush_margin","water_level","ramp","blend_table","constraints","coat_progress","measured_layers","measured_grains"]:
     snapshot[key]=kernel.get(key)
    var saved=FileAccess.open_compressed(cache_path,FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
    if saved:saved.store_var(snapshot)
  if kernel.v8_bridge!=null:
   if kernel.v8_bridge.revision<0:kernel.v8_bridge.initialize(kernel)
   answer.merge(kernel.v8_bridge.last_stats)
  mutex.lock();result=answer;mutex.unlock()
 if kernel.v8_bridge!=null:kernel.v8_bridge.close()
func submit(job:Dictionary)->void:
 assert(not busy);busy=true;mutex.lock();pending=job;mutex.unlock();wake.post()
func command(kind:String,value:Variant=null)->void:
 if not thread.is_started():return
 if kind not in ["clear","depth","melt"]:return
 if is_instance_valid(get_parent().get("object_snow")):get_parent().object_snow.command(kind,value)
 if kind=="depth":
  # Queue an actual coat mutation with the shelter present at this input event.
  commands.append({"type":kind,"value":float(value),"trees":tree_shelters().duplicate(true)})
  depth_offset+=float(value)
  branch_snow_metres=clampf(branch_snow_metres+float(value)*.1524,0.,.4572)
  return
 if kind=="clear":
  depth_offset=0.0
  branch_snow_metres=0.0
  epoch+=1;earned_snow=0;commands.clear();contact_queue.clear();cursor=0;flakes.multimesh.visible_instance_count=0
  if gpu_field!=null:
   gpu_field.apply(PackedInt32Array(),true)
   gpu_field.refresh_bank(PackedInt32Array(),true)
 commands.append({"type":kind,"value":value})
func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Snow / main thread",stamp)

func _profiled_process(delta:float)->void:
 if ready_field and not paused and gpu_trial==null:
  branch_snow_metres=minf(.4572,branch_snow_metres+minf(delta,.25)*intensity*.000254)
 if gpu_trial!=null:
  process_gpu_trial(delta);return
 credit+=minf(0.25,delta)
 if not paused:earned_snow+=minf(0.25,delta)*intensity/60.0
 if not paused:clock+=delta
 mutex.lock();var answer:=result;result={};mutex.unlock()
 if not answer.is_empty():
  busy=false
  if not ready_field:setup_ms=(Time.get_ticks_usec()-setup_started)/1000.0;setup_cached=answer.get("setup_cached",false)
  ready_field=true
  if uses_gpu_authority:
   gpu_trial=preload("res://snow_baseline_owner.gd").new() if uses_baseline else preload("res://snow_gpu_authority_owner.gd").new();gpu_trial.prepare(kernel)
   last_stats={"authority":"GPU TRIAL","eligible":kernel.missing_counts[2],"first_missing":kernel.missing_counts[0],"pending_grains":0.0}
   ready_field=false;return
  # Limits are independent of clear epochs; keep initialization masks even if a clear was clicked.
  if not answer.constraints.is_empty():
   constraint_texture.set_image(Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,answer.constraints))
  if answer.epoch==epoch:
   var start:=Time.get_ticks_usec()
   # Separate ordered dispatches: contact/refill alpha wins over deposited RGB.
   if not answer.full_coats.is_empty():gpu_field.replace_coats(answer.full_coats)
   gpu_field.apply(answer.helper_patch,answer.reset and answer.full_coats.is_empty())
   gpu_field.apply(answer.patch)
   gpu_field.refresh_bank(answer.cut_indices,answer.reset)
   pass # Worker results never rewind the render clock.
   if answer.reset:cursor=0;flakes.multimesh.visible_instance_count=0
   for f in answer.spawned:
    var at:=cursor%LIMIT
    flakes.multimesh.set_instance_transform(at,Transform3D(Basis.IDENTITY,Vector3(f.x,f.y+preload("res://terrain_contours.gd").lift(f.x,f.z),f.z)))
    flakes.multimesh.set_instance_custom_data(at,Color(f.birth,f.life,f.phase,1))
    cursor+=1
   flakes.multimesh.visible_instance_count=mini(cursor,LIMIT)
   if answer.has("helper_error"):
    paused=true;push_error("Snow V8 helper stopped; earned accumulation retained: "+str(answer.helper_error))
   last_stats={"depth_revision":answer.depth_revision,"helper_error":answer.get("helper_error",""),"v8_ms":answer.get("v8_ms",0),"mirror_ms":answer.get("mirror_ms",0),"depth_roundtrip_ms":answer.get("depth_roundtrip_ms",0),"depth_encode_ms":answer.get("depth_encode_ms",0),"bulk_mirror_bytes":answer.get("bulk_mirror_bytes",0),"worker_ms":answer.compute_ms,"apply_ms":(Time.get_ticks_usec()-start)/1000.0,"flakes":answer.flakes,"pending_grains":answer.pending_grains,"upload_bytes":answer.full_coats.size()+(answer.patch.size()+answer.helper_patch.size())*4,"first_missing":answer.first_missing,"second_missing":answer.second_missing,"eligible":answer.eligible}
 RenderingServer.global_shader_parameter_set("snow_clock",clock)
 flakes.visible=show_flakes
 if ready_field and (depth_offset>0 or intensity>0 or last_stats.get("first_missing",0)<last_stats.get("eligible",0)):
  var battlefield=get_parent().get_parent()
  if battlefield.get("views")!=null:
   for actor in battlefield.views.values():contact_queue.append_array(actor.snow_contacts())
  if contact_queue.size()>4096:contact_queue=contact_queue.slice(-4096)
 if busy or (credit<0.1 and commands.is_empty()):return
 if depth_offset<=0 and intensity<=0 and commands.is_empty() and last_stats.get("flakes",0)==0 and last_stats.get("first_missing",0)==last_stats.get("eligible",0):return
 var owner=get_parent();var contacts:Array=contact_queue;contact_queue=[];var bodies:Array=[]
 # Falling and resting bodies use height-aware articulated contacts every frame.
 # Do not apply an unconditionally full-depth final silhouette over those contacts.
 var job:Dictionary={"epoch":epoch,"depth_offset":depth_offset,"clock":clock,"dt":credit,"earned_snow":earned_snow,"intensity":intensity,"paused":paused,"show_flakes":show_flakes,"water":owner.rain_state.water,"contacts":contacts,"bodies":bodies,"trees":tree_shelters(),"commands":commands.duplicate(true)}
 commands.clear();credit=0;earned_snow=0;submit(job)
func _exit_tree()->void:
 mutex.lock();stopping=true;mutex.unlock();wake.post()
 if thread.is_started():thread.wait_to_finish()
 RenderingServer.global_shader_parameter_set("snow_constraints",null)
 RenderingServer.global_shader_parameter_set("ground_snow",null)
 RenderingServer.global_shader_parameter_set("snow_track_bank",null)
 if gpu_field!=null:gpu_field.dispose()
 if gpu_trial!=null:gpu_trial.dispose()
 RenderingServer.global_shader_parameter_set("snow_clock",0.0)

# Source shelter core/lobes, calibrated to the actual imported crown bounds.
func tree_shelters()->Array:
 var forest=get_parent().get_node_or_null("Trees")
 var signature:String=get_parent().season
 if forest!=null:
  signature+=str(forest.get_instance_id())+str(forest.is_visible_in_tree())
  for tree in forest.get_children():signature+=str(tree.get_instance_id())+str(tree.is_visible_in_tree())+str(tree.transform)
 if shelter_season==signature:return shelter_cache
 shelter_season=signature
 shelter_cache=[]
 var entries:Array=shelter_cache
 if forest==null or not forest.is_visible_in_tree():return entries
 for tree in forest.get_children():
  if not tree.is_visible_in_tree():continue
  if get_parent().season=="Winter" and not tree.get_meta("evergreen",false):continue
  var box:=AABB();var found:=false
  for mesh in tree.find_children("*","MeshInstance3D",true,false):
   if mesh.name.begins_with("Outline") or mesh.name=="ObjectSnow" or not mesh.is_visible_in_tree():continue
   var b:AABB=mesh.global_transform*mesh.get_aabb()
   box=b if not found else box.merge(b);found=true
  if found:entries.append({"x":tree.position.x,"y":tree.position.z,"radius":maxf(box.size.x,box.size.z)*0.5*1.15,"core":0.26,"irregular":true})
 return entries


# Explicit trial only: the worker initializes static terrain data, then remains idle.
# Runtime snow mutations and persistence are owned by the GPU; no CPU coat mirror.
func process_gpu_trial(delta:float)->void:
 ready_field=gpu_trial.ready
 credit+=minf(.25,delta)
 if not paused:earned_snow+=(delta if preload("res://snow_backend.gd").baseline_enabled() else minf(.25,delta))*intensity/60.;clock+=delta
 RenderingServer.global_shader_parameter_set("snow_clock",clock)
 if not ready_field:return
 texture=gpu_trial.gpu.texture
 flakes.visible=show_flakes
 # Only the baseline owner can prove that no retained local snow exists.
 if uses_baseline and gpu_trial.can_sleep() and earned_snow<=0. and commands.is_empty():
  var battlefield=get_parent().get_parent()
  if battlefield.get("views")!=null:
   for actor in battlefield.views.values():actor.calibrate_snow_feet()
  contact_queue.clear();credit=0.
  last_stats.merge(gpu_trial.stats,true)
  last_stats["inactive_sleep"]=true
  return
 last_stats["inactive_sleep"]=false
 if not paused and show_flakes:
  gpu_flake_credit+=delta*FLAKES_PER_SECOND*intensity
  var count:=mini(2048,floori(gpu_flake_credit));gpu_flake_credit-=count
  for j in count:
   var i:=gpu_rng.randi_range(0,SIZE*SIZE-1);var at:=cursor%LIMIT
   var point:=Vector3(kernel.bounds.x+(i%SIZE+.5)*kernel.bounds.z/SIZE,kernel.heights[i],kernel.bounds.y+(floori(float(i)/SIZE)+.5)*kernel.bounds.w/SIZE)
   point.y+=preload("res://terrain_contours.gd").lift(point.x,point.z)
   flakes.multimesh.set_instance_transform(at,Transform3D(Basis.IDENTITY,point))
   flakes.multimesh.set_instance_custom_data(at,Color(clock,gpu_rng.randf_range(100,200)/65.,gpu_rng.randf()*TAU,1));cursor+=1
  flakes.multimesh.visible_instance_count=mini(cursor,LIMIT)
 var battlefield=get_parent().get_parent()
 if battlefield.get("views")!=null:
  for actor in battlefield.views.values():contact_queue.append_array(actor.snow_contacts())
 if gpu_trial.busy:return
 last_stats.merge(gpu_trial.stats,true)
 last_stats["pending_grains"]=gpu_trial.grain_credit
 if credit<(0.1 if preload("res://snow_backend.gd").baseline_enabled() else 1./120.) and commands.is_empty():return
 for item in commands:
  if item.type=="clear":gpu_trial.grain_credit=0.;earned_snow=0.;gpu_flake_credit=0.
 gpu_trial.submit(earned_snow,commands.duplicate(true),contact_queue,tree_shelters(),get_parent().rain_state.water)
 commands.clear();contact_queue=[];credit=0.;earned_snow=0.
