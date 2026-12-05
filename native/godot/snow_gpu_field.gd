extends RefCounted
# Sparse changed texels, equivalent to the browser worker patch. GPU field stays resident.
var bank=preload("res://snow_track_bank.gd").new()
var texture:=Texture2DRD.new()
var rd:RenderingDevice
var target:RID
var shader:RID
var pipeline:RID
var buffer:RID
var uniforms:RID
var capacity:=0
var size:=0
func prepare(n:int)->void:
 size=n;RenderingServer.call_on_render_thread(initialize)
func initialize()->void:
 rd=RenderingServer.get_rendering_device()
 var format:=RDTextureFormat.new();format.width=size;format.height=size;format.format=RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
 format.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 target=rd.texture_create(format,RDTextureView.new())
 rd.texture_clear(target,Color(0,0,0,0),0,1,0,1)
 var source:=RDShaderSource.new();source.source_compute="""#version 450
layout(local_size_x=256) in;
layout(set=0,binding=0,rgba8) uniform writeonly image2D field;
layout(set=0,binding=1,std430) readonly buffer Patch { uvec2 entries[]; } changes;
layout(push_constant,std430) uniform Params { uint count; uint width; uint pad0; uint pad1; } params;
void main(){uint i=gl_GlobalInvocationID.x;if(i>=params.count)return;uvec2 p=changes.entries[i];imageStore(field,ivec2(p.x%params.width,p.x/params.width),unpackUnorm4x8(p.y));}
"""
 var spirv=rd.shader_compile_spirv_from_source(source)
 assert(spirv.compile_error_compute.is_empty(),spirv.compile_error_compute)
 shader=rd.shader_create_from_spirv(spirv);pipeline=rd.compute_pipeline_create(shader)
 texture.texture_rd_rid=target
 bank.initialize(rd,target,size)
func apply(patch:PackedInt32Array,reset:bool=false)->void:
 RenderingServer.call_on_render_thread(apply_render.bind(patch,reset))
func apply_render(patch:PackedInt32Array,reset:bool)->void:
 if reset:rd.texture_clear(target,Color(0,0,0,0),0,1,0,1)
 if patch.is_empty():return
 var data:=patch.to_byte_array()
 if data.size()>capacity:
  if uniforms.is_valid():rd.free_rid(uniforms)
  if buffer.is_valid():rd.free_rid(buffer)
  capacity=1024
  while capacity<data.size():capacity*=2
  buffer=rd.storage_buffer_create(capacity)
  var image_uniform:=RDUniform.new();image_uniform.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;image_uniform.binding=0;image_uniform.add_id(target)
  var storage:=RDUniform.new();storage.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER;storage.binding=1;storage.add_id(buffer)
  uniforms=rd.uniform_set_create([image_uniform,storage],shader,0)
 rd.buffer_update(buffer,0,data.size(),data)
 var list:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,uniforms,0)
 var params:=PackedInt32Array([patch.size()/2,size,0,0]).to_byte_array()
 rd.compute_list_set_push_constant(list,params,16);rd.compute_list_dispatch(list,ceili(float(patch.size()/2)/256),1,1);rd.compute_list_end()
func refresh_bank(indices:PackedInt32Array,reset:bool=false)->void:
 RenderingServer.call_on_render_thread(bank.refresh.bind(indices,reset))
func dispose()->void:
 texture.texture_rd_rid=RID()
 RenderingServer.call_on_render_thread(release)
func release()->void:
 bank.release()
 for rid in [uniforms,buffer,pipeline,shader,target]:
  if rid.is_valid():rd.free_rid(rid)



func replace_coats(bytes:PackedByteArray)->void:
 RenderingServer.call_on_render_thread(replace_render.bind(bytes))
func replace_render(bytes:PackedByteArray)->void:
 assert(bytes.size()==size*size*4)
 rd.texture_update(target,0,bytes)
