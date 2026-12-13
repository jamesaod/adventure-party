extends CompositorEffect
# Existing silhouette render is shared; only two R8 history planes and one mask are added.
var silhouette:RID
var strength:=1.0
var rd:RenderingDevice
var shader:RID
var pipeline:RID
var sampler:RID
var ping:=false
var frames:=0
var last_size:=Vector2i.ZERO
var profile_enabled:=false
var mask_gpu_ms:=0.0
var error:=""
var capture_mask:=false
var captured:=PackedByteArray()
func _init():
 effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
 needs_motion_vectors=true
 enabled=false
 RenderingServer.call_on_render_thread(initialize)
func initialize():
 rd=RenderingServer.get_rendering_device()
 var source=RDShaderSource.new();source.source_compute=preload("res://actor_taa_mask.gd").SOURCE
 var spirv=rd.shader_compile_spirv_from_source(source)
 error=spirv.compile_error_compute
 if not error.is_empty():push_error(error);return
 shader=rd.shader_create_from_spirv(spirv)
 pipeline=rd.compute_pipeline_create(shader)
 var state=RDSamplerState.new();state.mag_filter=RenderingDevice.SAMPLER_FILTER_NEAREST;state.min_filter=RenderingDevice.SAMPLER_FILTER_NEAREST
 sampler=rd.sampler_create(state)
func uniform(binding:int,type:int,ids:Array)->RDUniform:
 var u=RDUniform.new();u.binding=binding;u.uniform_type=type
 for id in ids:u.add_id(id)
 return u
func _render_callback(_type:int,data:RenderData):
 if not pipeline.is_valid() or not silhouette.is_valid():return
 var buffers:RenderSceneBuffersRD=data.get_render_scene_buffers()
 if not buffers.get_use_taa():return
 var size=buffers.get_internal_size()
 if size.x<=0 or size.y<=0:return
 var reset=not buffers.has_texture("actor_taa","mask") or size!=last_size
 if reset:
  buffers.clear_context("actor_taa");last_size=size;ping=false
  var usage=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
  for name in ["mask","a","b"]:buffers.create_texture("actor_taa",name,RenderingDevice.DATA_FORMAT_R8_UNORM,usage,RenderingDevice.TEXTURE_SAMPLES_1,size,1,1,false,false)
 var current=RenderingServer.texture_get_rd_texture(silhouette)
 if not current.is_valid():return
 var previous=buffers.get_texture("actor_taa","a" if ping else "b")
 var next=buffers.get_texture("actor_taa","b" if ping else "a")
 var mask=buffers.get_texture("actor_taa","mask")
 var uniforms:Array[RDUniform]=[uniform(0,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,current]),uniform(1,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,previous]),uniform(2,RenderingDevice.UNIFORM_TYPE_IMAGE,[mask]),uniform(3,RenderingDevice.UNIFORM_TYPE_IMAGE,[next]),uniform(4,RenderingDevice.UNIFORM_TYPE_IMAGE,[buffers.get_velocity_layer(0)])]
 var set_id=UniformSetCacheRD.get_cache(shader,0,uniforms)
 var params=PackedFloat32Array([float(size.x),float(size.y),1. if reset else 0.,strength]).to_byte_array()
 if profile_enabled:
  var begin=0
  for i in rd.get_captured_timestamps_count():
   var name=rd.get_captured_timestamp_name(i)
   if name=="ActorCleanupBegin":begin=rd.get_captured_timestamp_gpu_time(i)
   elif name=="ActorCleanupEnd" and begin>0:mask_gpu_ms=(rd.get_captured_timestamp_gpu_time(i)-begin)/1000000.
  rd.capture_timestamp("ActorCleanupBegin")
 var list=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,set_id,0);rd.compute_list_set_push_constant(list,params,16);rd.compute_list_dispatch(list,ceili(size.x/8.),ceili(size.y/8.),1);rd.compute_list_end()
 if profile_enabled:rd.capture_timestamp("ActorCleanupEnd")
 ping=not ping;frames+=1
 if capture_mask:
  captured=rd.texture_get_data(mask,0);capture_mask=false
func _notification(what):
 if what==NOTIFICATION_PREDELETE:
  if is_instance_valid(rd):
   if shader.is_valid():rd.free_rid(shader)
   if sampler.is_valid():rd.free_rid(sampler)
