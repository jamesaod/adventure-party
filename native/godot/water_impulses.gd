extends Node
# Shared bounded waves; rain cannot displace actor/projectile pulses.
const LIMIT:=24
const RAIN_LIMIT:=16
const LIFETIME:=1.65
var events:Array=[]
var material:ShaderMaterial
var world_scale:=1.
var emitted:=0
var flow=preload("res://stream_flow.gd").new()
func prepare(target:ShaderMaterial,scale_factor:float)->void:
 material=target;world_scale=scale_factor;set_process(false);sync()
func emit_at(point:Vector3,strength:float=1.,kind:String="movement")->void:
 var rain_index:=-1;var rain_count:=0
 for i in events.size():
  if events[i].kind=="rain":
   rain_count+=1
   if rain_index<0:rain_index=i
 if kind=="rain" and (rain_count>=RAIN_LIMIT or events.size()>=LIMIT):
  if rain_index<0:return
  events.remove_at(rain_index)
 elif events.size()>=LIMIT:events.remove_at(rain_index if rain_index>=0 else 0)
 var point2:=Vector2(point.x,point.z)
 events.append({"p":point2,"age":0.,"amplitude":clampf(strength,.15,2.),"kind":kind,"size":.85 if kind=="rain" else 1.1 if kind=="arrow" else 1.,"velocity":flow.velocity(point2)})
 emitted+=1;set_process(true);sync()
func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Water / circular waves",stamp)

func _profiled_process(delta:float)->void:
 for event in events:
  event.age+=delta
  var next:Vector2=event.p+event.velocity*delta
  if preload("res://outdoor_field.gd").sample(next.x,next.y).y>.001:event.p=next
 events=events.filter(func(event):return event.age<LIFETIME)
 sync();set_process(not events.is_empty())
func sync()->void:
 if material==null:return
 var data:=PackedVector4Array();data.resize(LIMIT)
 var sizes:=PackedFloat32Array();sizes.resize(LIMIT)
 for i in events.size():
  var event:Dictionary=events[i]
  data[i]=Vector4(event.p.x,event.p.y,event.age,event.amplitude)
  sizes[i]=event.size
 material.set_shader_parameter("impulses",data)
 material.set_shader_parameter("impulse_sizes",sizes)
 material.set_shader_parameter("impulse_count",events.size())
 material.set_shader_parameter("impulse_scale",world_scale)
