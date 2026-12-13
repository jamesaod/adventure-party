extends "res://snow_gpu_authority_owner.gd"
var elapsed:=0.0
# Main-thread mirror, published only after render-thread work completes.
var known_empty:=false
func initialized()->void:
 known_empty=true
 super.initialized()
func finished(value:Dictionary)->void:
 known_empty=value.get("known_empty",false)
 super.finished(value)
func can_sleep()->bool:return ready and not busy and known_empty
func prepare(k)->void:
 gpu=preload("res://snow_baseline_gpu.gd").new()
 super.prepare(k)
func initialize(k)->void:
 gpu.initialize(k,PackedInt32Array(),RenderingServer.get_rendering_device())
 bank.extent=Vector2(k.bounds.z,k.bounds.w);bank.initialize(gpu.rd,gpu.image,gpu.n)
 gpu.initialize_local(bank.target)
 RenderingServer.global_shader_parameter_set("ground_snow",gpu.texture)
 RenderingServer.global_shader_parameter_set("snow_track_bank",bank.texture)
 RenderingServer.global_shader_parameter_set("snow_constraints",gpu.constraint_texture)
 RenderingServer.global_shader_parameter_set("snow_local_history",gpu.local_texture)
 RenderingServer.global_shader_parameter_set("snow_uniform_baseline",0.)
 RenderingServer.global_shader_parameter_set("grass_snow_empty",true)
 RenderingServer.global_shader_parameter_set("snow_baseline_trial",true)
 call_deferred("initialized")
func submit(earned:float,commands:Array,contacts:Array,trees:Array,water_value:float)->void:
 assert(not busy);busy=true
 RenderingServer.call_on_render_thread(run_baseline.bind(earned,commands,contacts,trees,water_value))
func run_baseline(earned:float,commands:Array,contacts:Array,trees:Array,water_value:float)->void:
 var began:=Time.get_ticks_usec();var key:=JSON.stringify(trees)
 # Commit history at the OLD baseline before changing exposure or water masks.
 if key!=shelter_key:gpu.shelters(trees);gpu.reconcile();shelter_key=key
 if absf(water_value-water_level)>=.002:gpu.water(water_value);gpu.reconcile();water_level=water_value
 for command in commands:
  match command.type:
   "clear":gpu.clear_local();previous.clear();held.clear();elapsed=0.
   "depth":
    var event_key:String=JSON.stringify(command.trees)
    if event_key!=shelter_key:gpu.shelters(command.trees);gpu.reconcile();shelter_key=event_key
    gpu.edit_depth(command.value*.1524)
   "melt":gpu.melt_local(command.value)
 if key!=shelter_key:gpu.shelters(trees);gpu.reconcile();shelter_key=key
 # earned arrives in legacy seconds/60 units; rate is 0.00254 metres per 10 seconds.
 elapsed+=earned*60.;gpu.advance(earned*60.)
 for contact in contacts:stamp(contact)
 if earned>0.:
  for contact in held.values():gpu.brush(Vector2(contact.x,contact.z),contact.angle,contact.length*.5,contact.width*.5,contact.clearance)
 gpu.refresh()
 RenderingServer.global_shader_parameter_set("snow_uniform_baseline",gpu.baseline)
 RenderingServer.global_shader_parameter_set("grass_snow_empty",gpu.known_empty)
 call_deferred("finished",{"known_empty":gpu.known_empty,"authority":"BASELINE TRIAL","baseline_inches":minf(.4572,gpu.baseline)/.0254,"snow_seconds":elapsed,"gpu_enqueue_ms":(Time.get_ticks_usec()-began)/1000.,"pending_grains":0.,"upload_bytes":0})
func release()->void:
 RenderingServer.global_shader_parameter_set("grass_snow_empty",false)
 RenderingServer.global_shader_parameter_set("snow_baseline_trial",false)
 gpu.release();bank.release()
