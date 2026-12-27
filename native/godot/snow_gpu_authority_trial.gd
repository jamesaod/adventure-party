extends RefCounted
## Isolated compute authority trial. CPU provides immutable masks and input events only.
var rd:RenderingDevice
var image:RID
var canopy_image:RID
var constraint_image:RID
var constraint_texture:=Texture2DRD.new()
var cuts:RID
var doses:RID
var masks:RID
var tables:RID
var index:RID
var events:RID
var shader:RID
var pipeline:RID
var uniforms:RID
var n:int
var index_bytes:int
var bounds:Vector4
var event_capacity:=0
var owns_device:=true
var texture:=Texture2DRD.new()
func initialize(k,prepared_masks:PackedInt32Array=PackedInt32Array(),device:RenderingDevice=null)->void:
 n=k.size;bounds=k.bounds;owns_device=device==null;rd=RenderingServer.create_local_rendering_device() if owns_device else device
 var format:=RDTextureFormat.new();format.width=n;format.height=n;format.format=RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
 format.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 constraint_image=rd.texture_create(format,RDTextureView.new());image=rd.texture_create(format,RDTextureView.new());rd.texture_clear(image,Color(0,0,0,0),0,1,0,1)
 var canopy_format:=RDTextureFormat.new();canopy_format.width=1024;canopy_format.height=1024;canopy_format.format=RenderingDevice.DATA_FORMAT_R8_UNORM;canopy_format.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
 canopy_image=rd.texture_create(canopy_format,RDTextureView.new())
 cuts=rd.storage_buffer_create(n*n*4)
 doses=rd.storage_buffer_create(n*n*4+16)
 masks=rd.storage_buffer_create(n*n*8)
 if not prepared_masks.is_empty():rd.buffer_update(masks,0,prepared_masks.size()*4,prepared_masks.to_byte_array())
 else:pack_masks(k)
 var bytes:PackedByteArray=k.blend_table.to_byte_array()
 for value in k.ramp:bytes.append_array(PackedInt32Array([int(value)]).to_byte_array())
 var entries:=PackedInt32Array();entries.resize(32);entries.fill(0)
 var points:=PackedInt32Array()
 for b in k.brushes.size():
  entries[b*2]=1313+points.size();entries[b*2+1]=k.brushes[b].size()
  for point in k.brushes[b]:points.append_array([int(point.x),int(point.y),int(point.dose)])
 bytes.append_array(entries.to_byte_array());bytes.append_array(points.to_byte_array())
 tables=rd.storage_buffer_create(bytes.size(),bytes)
 index_bytes=(3+2*(n+1)+2*n*ceili(float(n)/32))*4;index=rd.storage_buffer_create(index_bytes)
 var source:=RDShaderSource.new();source.source_compute=FileAccess.get_file_as_string("res://snow_gpu_authority_trial.comp").replace("#[compute]", "")
 var spirv=rd.shader_compile_spirv_from_source(source);assert(spirv.compile_error_compute.is_empty(),spirv.compile_error_compute)
 shader=rd.shader_create_from_spirv(spirv);pipeline=rd.compute_pipeline_create(shader)
 set_events(PackedFloat32Array([0,0,0,0]));dispatch(3);dispatch(14,0,0,Vector4.ZERO);recount();flush()
 if not owns_device:texture.texture_rd_rid=image;constraint_texture.texture_rd_rid=constraint_image
func set_events(data:PackedFloat32Array)->void:
 var bytes:=data.to_byte_array()
 if bytes.size()>event_capacity:
  if uniforms.is_valid():rd.free_rid(uniforms)
  if events.is_valid():rd.free_rid(events)
  event_capacity=maxi(16,bytes.size());events=rd.storage_buffer_create(event_capacity)
  var list:Array[RDUniform]=[]
  for binding in 9:
   var u:=RDUniform.new();u.binding=binding;u.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE if binding in [0,7,8] else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
   u.add_id([image,cuts,masks,tables,index,events,doses,constraint_image,canopy_image][binding]);list.append(u)
  uniforms=rd.uniform_set_create(list,shader,0)
 rd.buffer_update(events,0,bytes.size(),bytes)
func dispatch(mode:int,count:int=0,extra:int=0,edit:Vector4=Vector4.ZERO,shape:Vector4=Vector4.ZERO)->void:
 var params:=PackedInt32Array([mode,n,count,extra]).to_byte_array()
 params.append_array(PackedFloat32Array([edit.x,edit.y,edit.z,edit.w,shape.x,shape.y,shape.z,shape.w,bounds.x,bounds.y,bounds.z,bounds.w]).to_byte_array())
 var list:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,uniforms,0);rd.compute_list_set_push_constant(list,params,64)
 var groups:int=1 if mode in [1,5,10] else n if mode==4 else 4096 if mode==13 else ceili(float(count if mode in [2,8,11,12,15] else n*n)/256)
 # Dispatch 2-D beyond the device X workgroup limit requires a shader linear index.
 rd.compute_list_dispatch(list,mini(groups,32768),ceili(float(groups)/32768),1);rd.compute_list_end()
func recount()->void:
 rd.buffer_clear(index,0,index_bytes);dispatch(4);dispatch(5)
func adjust(layers:float)->void:
 dispatch(0,0,0,Vector4(layers,0,0,0));recount()
func deposits(data:PackedFloat32Array)->void:
 set_events(data);dispatch(10,data.size()/4);dispatch(8,data.size()/4);dispatch(9);dispatch(1,data.size()/4)
func brush(at:Vector2,angle:float,half:float,width:float,clearance:float)->void:
 var reach:=sqrt(half*half+width*width);var lo:Vector2=(at-Vector2.ONE*reach-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)*n
 var hi:Vector2=(at+Vector2.ONE*reach-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)*n
 var x0:=maxi(0,floori(lo.x)-1);var y0:=maxi(0,floori(lo.y)-1);var w:=mini(n,ceili(hi.x)+1)-x0;var h:=mini(n,ceili(hi.y)+1)-y0
 if w>0 and h>0:dispatch(2,w*h,w,Vector4(x0,y0,half,clearance),Vector4(at.x,at.y,angle,width))
func generated_deposits(count:int,seed_value:int)->void:
 if count*16>event_capacity:
  var data:=PackedFloat32Array();data.resize(count*4);set_events(data)
 dispatch(11,count,seed_value);dispatch(10,count);dispatch(8,count);dispatch(9);dispatch(1,count)
func flush()->void:
 if owns_device:rd.submit();rd.sync()
func snapshot()->PackedByteArray:return rd.texture_get_data(image,0)
func counts()->PackedInt32Array:return rd.buffer_get_data(index,0,12).to_int32_array()
func release()->void:
 texture.texture_rd_rid=RID();constraint_texture.texture_rd_rid=RID()
 for rid in [uniforms,events,index,tables,masks,cuts,doses,pipeline,shader,image,constraint_image,canopy_image]:
  if rid.is_valid():rd.free_rid(rid)
 if owns_device:rd.free()

func pack_masks(k)->void:
 var source:=RDShaderSource.new();source.source_compute="""#version 450
layout(local_size_x=256) in;
layout(set=0,binding=0,std430) readonly buffer A{uint v[];} a;
layout(set=0,binding=1,std430) readonly buffer B{uint v[];} b;
layout(set=0,binding=2,std430) readonly buffer C{uint v[];} c;
layout(set=0,binding=3,std430) readonly buffer D{uint v[];} d;
layout(set=0,binding=5,std430) readonly buffer F{float v[];} f;
layout(set=0,binding=4,std430) writeonly buffer E{uvec2 v[];} e;
layout(push_constant,std430) uniform P{uint count;} p;
uint byteA(uint i){return (a.v[i/4]>>((i%4)*8))&255;}
void main(){uint i=gl_GlobalInvocationID.x+gl_WorkGroupID.y*32768u*256u;if(i>=p.count)return;e.v[i]=uvec2(byteA(i*3)|(byteA(i*3+1)<<8)|(byteA(i*3+2)<<16)|(uint(round(f.v[i]/.1524*255.))<<24),((b.v[i/4]>>((i%4)*8))&255)|(((c.v[i/4]>>((i%4)*8))&255)==2u?1792u:(((c.v[i/4]>>((i%4)*8))&255)*768u))|(((d.v[i]>>24)&255)<<16));}
"""
 var sp=rd.shader_compile_spirv_from_source(source);assert(sp.compile_error_compute.is_empty(),sp.compile_error_compute)
 var sh:=rd.shader_create_from_spirv(sp);var pipe:=rd.compute_pipeline_create(sh);var list:Array[RDUniform]=[];var buffers:Array[RID]=[]
 for data:PackedByteArray in [k.limits,k.exposure,k.base_allowed,k.constraints]:buffers.append(rd.storage_buffer_create(data.size(),data))
 buffers.append(masks);buffers.append(rd.storage_buffer_create(k.depths.size()*4,k.depths.to_byte_array()))
 for binding in 6:
  var u:=RDUniform.new();u.binding=binding;u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER;u.add_id(buffers[binding]);list.append(u)
 var set_id:=rd.uniform_set_create(list,sh,0);var dispatch_id:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(dispatch_id,pipe);rd.compute_list_bind_uniform_set(dispatch_id,set_id,0)
 rd.compute_list_set_push_constant(dispatch_id,PackedInt32Array([n*n]).to_byte_array(),4)
 var groups:=ceili(float(n*n)/256);rd.compute_list_dispatch(dispatch_id,mini(groups,32768),ceili(float(groups)/32768),1);rd.compute_list_end()
 flush()
 rd.free_rid(set_id);rd.free_rid(pipe);rd.free_rid(sh)
 for i in [0,1,2,3,5]:rd.free_rid(buffers[i])

func region(mode:int,at:Vector2,radius:float,amount:float)->void:
 var grid:int=1024 if mode==12 else n
 var reach:=radius*1.22 if mode==12 else radius
 var lo:Vector2=(at-Vector2.ONE*reach-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)*grid
 var hi:Vector2=(at+Vector2.ONE*reach-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)*grid
 var x0:=maxi(0,floori(lo.x));var y0:=maxi(0,floori(lo.y));var w:=mini(grid,ceili(hi.x)+1)-x0;var h:=mini(grid,ceili(hi.y)+1)-y0
 if w>0 and h>0:dispatch(mode,w*h,w,Vector4(x0,y0,0,0),Vector4(at.x,at.y,radius,amount))
func shelters(trees:Array)->void:
 dispatch(13)
 for tree in trees:region(12,Vector2(tree.x,tree.y),tree.radius,tree.core)
 dispatch(19);recount()
func water(value:float)->void:
 dispatch(14,0,0,Vector4(value,0,0,0));recount()
