extends RefCounted
## Opt-in render-thread authority. No simulation texture readback during play.
var gpu=preload("res://snow_gpu_authority_trial.gd").new()
var bank=preload("res://snow_gpu_authority_bank.gd").new()
var ready:=false
var busy:=true
var stats:Dictionary={}
var previous:Dictionary={}
var held:Dictionary={}
var seed_value:=8276
var shelter_key:=""
var water_level:=-1.0
var grain_credit:=0.
var eligible_count:=0
var brush_mass:=0.
func prepare(k)->void:
 eligible_count=k.missing_counts[2]
 for brush in k.brushes:
  for point in brush:brush_mass+=point.dose/255.
 brush_mass/=maxi(1,k.brushes.size())
 RenderingServer.call_on_render_thread(initialize.bind(k))
func initialize(k)->void:
 gpu.initialize(k,PackedInt32Array(),RenderingServer.get_rendering_device())
 bank.extent=Vector2(k.bounds.z,k.bounds.w);bank.initialize(gpu.rd,gpu.image,gpu.n);bank.refresh_all()
 RenderingServer.global_shader_parameter_set("ground_snow",gpu.texture)
 RenderingServer.global_shader_parameter_set("snow_track_bank",bank.texture)
 RenderingServer.global_shader_parameter_set("snow_constraints",gpu.constraint_texture)
 call_deferred("initialized")
func initialized()->void:ready=true;busy=false
func submit(earned:float,commands:Array,contacts:Array,trees:Array,water_value:float)->void:
 assert(not busy);busy=true
 grain_credit+=earned*eligible_count/2.3*4.
 # Preserve earned work. Split transition tails across frames instead of issuing a long GPU dispatch.
 var count:=mini(8192,floori(grain_credit));grain_credit-=count
 RenderingServer.call_on_render_thread(run.bind(count,commands,contacts,trees,water_value))
func run(count:int,commands:Array,contacts:Array,trees:Array,water_value:float)->void:
 var began:=Time.get_ticks_usec();var key:=JSON.stringify(trees)
 if key!=shelter_key:gpu.shelters(trees);shelter_key=key
 if absf(water_value-water_level)>=.002:gpu.water(water_value);water_level=water_value
 for command in commands:
  match command.type:
   "clear":gpu.dispatch(3);gpu.recount();previous.clear();held.clear();count=0
   "depth":
    var event_trees:String=JSON.stringify(command.trees)
    if event_trees!=shelter_key:gpu.shelters(command.trees);shelter_key=event_trees
    gpu.adjust(command.value);previous.clear()
   "melt":gpu.region(15,Vector2(command.value.x,command.value.y),command.value.z,command.value.w);gpu.recount()
 if shelter_key!=key:gpu.shelters(trees);shelter_key=key
 if count>0:
  gpu.generated_deposits(count,seed_value);seed_value+=count
  gpu.dispatch(16,0,0,Vector4(float(count)*brush_mass/maxi(1,eligible_count),0,0,0))
 for contact in contacts:stamp(contact)
 # Resting contacts remain occupied and resist fresh snowfall.
 if count>0:
  for contact in held.values():gpu.brush(Vector2(contact.x,contact.z),contact.angle,contact.length*.5,contact.width*.5,contact.clearance)
 if count>0 or not commands.is_empty() or not contacts.is_empty():bank.refresh_all()
 call_deferred("finished",{"gpu_enqueue_ms":(Time.get_ticks_usec()-began)/1000.,"gpu_deposits":count,"pending_grains":grain_credit,"upload_bytes":0,"authority":"GPU TRIAL"})
func stamp(f:Dictionary)->void:
 var old:Dictionary=previous.get(f.id,{})
 previous[f.id]=f.duplicate()
 if f.get("occupied",false):held[f.id]=f.duplicate()
 if not old.is_empty() and Vector2(f.x-old.x,f.z-old.z).length()<.000492 and absf(wrapf(f.angle-old.angle,-PI,PI))<.01 and f.clearance>=old.clearance-.001:return
 var center:=Vector2(f.x,f.z)
 var join:bool=not old.is_empty() and f.time>old.time and f.time-old.time<=.2 and center.distance_to(Vector2(old.x,old.z))<.8*.4921259843
 var turn:float=wrapf(f.angle-float(old.get("angle",f.angle)),-PI,PI)
 var steps:=maxi(1,maxi(ceili(center.distance_to(Vector2(old.x,old.z))/(.07*.4921259843)),ceili(absf(turn)/.15))) if join else 1
 for step in range(1,steps+1):
  var a:=Vector2(old.x,old.z).lerp(center,float(step)/steps) if join else center
  var b:=Vector2(old.x,old.z).lerp(center,float(step-1)/steps) if join else center
  var angle:float=old.angle+turn*float(step)/steps if join else f.angle
  var c:=cos(angle);var sn:=sin(angle);var delta:=a-b
  var half:float=(f.length+absf(delta.x*c+delta.y*sn))*.5;var width:float=(f.width+absf(-delta.x*sn+delta.y*c))*.5
  var clearance:float=lerpf(old.clearance,f.clearance,float(step)/steps) if join else f.clearance
  gpu.brush((a+b)*.5,angle,half,width,clearance)
func finished(value:Dictionary)->void:stats=value;busy=false
func dispose()->void:RenderingServer.call_on_render_thread(release)
func release()->void:bank.release();gpu.release()
