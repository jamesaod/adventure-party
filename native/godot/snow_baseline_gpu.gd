extends "res://snow_gpu_authority_trial.gd"
## Persistent local depth/cuts with lazy baseline integration. Fixed 64-pixel work tiles.
var history:RID
var local_texture:=Texture2DRD.new()
var tile_flags:RID
var local_shader:RID
var local_pipeline:RID
var local_set:RID
var baseline:=0.0
# Conservative: only initialization/full clear proves no retained local snow.
var known_empty:=true
var bank_target:RID
func initialize_local(target:RID)->void:
 bank_target=target
 var f:=RDTextureFormat.new();f.width=n;f.height=n;f.format=RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
 f.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
 history=rd.texture_create(f,RDTextureView.new());tile_flags=rd.storage_buffer_create(ceili(float(n)/64)*ceili(float(n)/64)*4)
 var source:=RDShaderSource.new();source.source_compute=FileAccess.get_file_as_string("res://snow_baseline.comp")
 var sp=rd.shader_compile_spirv_from_source(source);assert(sp.compile_error_compute.is_empty(),sp.compile_error_compute)
 local_shader=rd.shader_create_from_spirv(sp);local_pipeline=rd.compute_pipeline_create(local_shader)
 var list:Array[RDUniform]=[]
 for b in 5:
  var u:=RDUniform.new();u.binding=b;u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER if b in [1,4] else RenderingDevice.UNIFORM_TYPE_IMAGE;u.add_id([history,masks,image,target,tile_flags][b]);list.append(u)
 local_set=rd.uniform_set_create(list,local_shader,0);local_dispatch(2);local_dispatch(0)
 if not owns_device:local_texture.texture_rd_rid=history
func local_dispatch(mode:int,lo:Vector2i=Vector2i.ZERO,span:Vector2i=Vector2i.ZERO,half:float=0.,shape:Vector4=Vector4.ZERO,clearance:float=0.)->void:
 if span==Vector2i.ZERO:span=Vector2i(n,n)
 var params:=PackedInt32Array([mode,n,0,0]).to_byte_array();params.encode_float(8,clearance)
 params.append_array(PackedFloat32Array([baseline,half,lo.x,lo.y,shape.x,shape.y,shape.z,shape.w,bounds.x,bounds.y,bounds.z,bounds.w]).to_byte_array())
 var list:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,local_pipeline);rd.compute_list_bind_uniform_set(list,local_set,0);rd.compute_list_set_push_constant(list,params,64)
 if mode in [3,4]:rd.compute_list_dispatch(list,4,4,ceili(float(n)/64)*ceili(float(n)/64))
 else:rd.compute_list_dispatch(list,ceili(float(span.x)/16),ceili(float(span.y)/16),1)
 rd.compute_list_end()
func brush(at:Vector2,angle:float,half:float,width:float,clearance:float)->void:
 var reach:=sqrt(half*half+width*width);var extent:=Vector2(bounds.z,bounds.w);var origin:=Vector2(bounds.x,bounds.y)
 var lo:=Vector2i(((at-Vector2.ONE*reach-origin)/extent*n).floor()).max(Vector2i.ZERO)
 var hi:=Vector2i(((at+Vector2.ONE*reach-origin)/extent*n).ceil()).min(Vector2i(n-1,n-1))
 if hi.x<lo.x or hi.y<lo.y:return
 # Include neighbouring tiles for the bank halo, even where only the bank is affected.
 var halo:=Vector2i(ceili(.5*n/extent.x)+1,ceili(.5*n/extent.y)+1)
 var flags:=PackedInt32Array([3]).to_byte_array();var across:=ceili(float(n)/64)
 for y in range(maxi(0,(lo.y-halo.y)/64),mini(across-1,(hi.y+halo.y)/64)+1):
  for x in range(maxi(0,(lo.x-halo.x)/64),mini(across-1,(hi.x+halo.x)/64)+1):rd.buffer_update(tile_flags,(y*across+x)*4,4,flags)
 local_dispatch(1,lo,hi-lo+Vector2i.ONE,half,Vector4(at.x,at.y,angle,width),clearance)
func reconcile()->void:local_dispatch(0)
func refresh()->void:local_dispatch(4)
func clear_local()->void:
 known_empty=true
 baseline=0.;rd.buffer_clear(tile_flags,0,ceili(float(n)/64)*ceili(float(n)/64)*4);local_dispatch(2);local_dispatch(0);rd.texture_clear(image,Color(0,0,0,0),0,1,0,1);rd.texture_clear(bank_target,Color(0,0,0,0),0,1,0,1)
func melt_local(v:Vector4)->void:
 var lo:=Vector2i(((Vector2(v.x,v.y)-Vector2.ONE*v.z-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)*n).floor()).max(Vector2i.ZERO)
 var hi:=Vector2i(((Vector2(v.x,v.y)+Vector2.ONE*v.z-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)*n).ceil()).min(Vector2i(n-1,n-1))
 if hi.x>=lo.x and hi.y>=lo.y:local_dispatch(5,lo,hi-lo+Vector2i.ONE,0.,v)
func local_snapshot()->PackedFloat32Array:return rd.texture_get_data(history,0).to_float32_array()
func release()->void:
 local_texture.texture_rd_rid=RID()
 for rid in [local_set,local_pipeline,local_shader,history,tile_flags]:
  if rid.is_valid():rd.free_rid(rid)
 super.release()

func advance(seconds:float)->void:
 if seconds>0.:known_empty=false
 baseline+=seconds*.000254

func snapshot()->PackedByteArray:
 local_dispatch(3);flush();return super.snapshot()

func edit_depth(amount:float)->void:
 if amount>0.:known_empty=false
 if baseline>.4572:
  local_dispatch(7,Vector2i.ZERO,Vector2i.ZERO,0.,Vector4(.4572,0,0,0));baseline=.4572
 reconcile();baseline=maxf(0.,baseline+amount);reconcile()
