extends RefCounted
## Original createFootprintLayer bank pass, cached in dirty fixed tiles.
var texture:=Texture2DRD.new()
var rd:RenderingDevice
var source:RID
var target:RID
var shader:RID
var pipeline:RID
var buffer:RID
var uniforms:RID
var capacity:=0
var size:=0
var extent:=Vector2(128,128)
func initialize(device:RenderingDevice,input:RID,n:int)->void:
 rd=device;source=input;size=n
 var format:=RDTextureFormat.new();format.width=n;format.height=n;format.format=RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
 format.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 target=rd.texture_create(format,RDTextureView.new());rd.texture_clear(target,Color(0,0,0,0),0,1,0,1)
 var code:=RDShaderSource.new();code.source_compute="""#version 450
layout(local_size_x=16,local_size_y=16) in;
layout(set=0,binding=0,rgba8) uniform readonly image2D cuts;
layout(set=0,binding=1,rgba8) uniform writeonly image2D banks;
layout(set=0,binding=2,std430) readonly buffer Tiles { ivec2 cells[]; } tiles;
layout(push_constant,std430) uniform Params { vec2 reach; uint width; uint count; uvec2 guard; } params;
shared uint occupied;
float sampleCut(vec2 p){ivec2 lo=ivec2(floor(p));vec2 f=fract(p);ivec2 hi=ivec2(int(params.width)-1);return mix(mix(imageLoad(cuts,clamp(lo,ivec2(0),hi)).a,imageLoad(cuts,clamp(lo+ivec2(1,0),ivec2(0),hi)).a,f.x),mix(imageLoad(cuts,clamp(lo+ivec2(0,1),ivec2(0),hi)).a,imageLoad(cuts,clamp(lo+ivec2(1,1),ivec2(0),hi)).a,f.x),f.y);}
void main(){uint id=gl_WorkGroupID.x+gl_WorkGroupID.y*1024;if(id>=params.count)return;if(gl_LocalInvocationIndex==0)occupied=0;barrier();ivec2 span=ivec2(16)+2*ivec2(params.guard);ivec2 low=tiles.cells[id]*16-ivec2(params.guard);for(uint j=gl_LocalInvocationIndex;j<uint(span.x*span.y);j+=256){ivec2 q=low+ivec2(int(j)%span.x,int(j)/span.x);q=clamp(q,ivec2(0),ivec2(params.width)-1);if(imageLoad(cuts,q).a>0.)atomicOr(occupied,1);}barrier();ivec2 p=tiles.cells[id]*16+ivec2(gl_LocalInvocationID.xy);if(any(greaterThanEqual(p,ivec2(params.width))))return;if(occupied==0){imageStore(banks,p,vec4(0.));return;}float center=imageLoad(cuts,p).a,edge=0.;for(int i=0;i<8;i++){float a=float(i)*.785398163;vec2 d=vec2(cos(a),sin(a))*params.reach;edge=max(edge,max(sampleCut(vec2(p)+d)*.55,sampleCut(vec2(p)+d*.5)));}float bank=max(0.,edge-center)*(1.-center);imageStore(banks,p,vec4(center,bank,float(occupied),max(center,bank)));}
"""
 var spirv=rd.shader_compile_spirv_from_source(code);assert(spirv.compile_error_compute.is_empty(),spirv.compile_error_compute)
 shader=rd.shader_create_from_spirv(spirv);pipeline=rd.compute_pipeline_create(shader);texture.texture_rd_rid=target
func refresh(indices:PackedInt32Array,reset:bool)->void:
 if reset:rd.texture_clear(target,Color(0,0,0,0),0,1,0,1)
 if indices.is_empty():return
 var reach:=Vector2(2.5*1.5/64.0,1.42*sqrt(3.0)*0.75/31.5)/extent*size
 var halo:=Vector2i(ceili(maxf(reach.x,0.5*size/extent.x))+1,ceili(maxf(reach.y,0.5*size/extent.y))+1);var tiles:Dictionary={}
 for i:int in indices:
  var x:int=i%size;var y:int=i/size
  for ty in range(maxi(0,(y-halo.y)/16),mini((size-1)/16,(y+halo.y)/16)+1):
   for tx in range(maxi(0,(x-halo.x)/16),mini((size-1)/16,(x+halo.x)/16)+1):tiles[Vector2i(tx,ty)]=true
 var packed:=PackedInt32Array()
 for tile:Vector2i in tiles:packed.append(tile.x);packed.append(tile.y)
 var data:=packed.to_byte_array()
 if data.size()>capacity:
  if uniforms.is_valid():rd.free_rid(uniforms)
  if buffer.is_valid():rd.free_rid(buffer)
  capacity=maxi(1024,data.size()*2);buffer=rd.storage_buffer_create(capacity)
  var a:=RDUniform.new();a.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;a.binding=0;a.add_id(source)
  var b:=RDUniform.new();b.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;b.binding=1;b.add_id(target)
  var c:=RDUniform.new();c.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER;c.binding=2;c.add_id(buffer)
  uniforms=rd.uniform_set_create([a,b,c],shader,0)
 rd.buffer_update(buffer,0,data.size(),data)
 var params:=PackedByteArray();params.resize(32);params.encode_float(0,reach.x);params.encode_float(4,reach.y);params.encode_u32(8,size);params.encode_u32(12,tiles.size());params.encode_u32(16,ceili(0.5*size/extent.x));params.encode_u32(20,ceili(0.5*size/extent.y))
 var list:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,uniforms,0);rd.compute_list_set_push_constant(list,params,32);rd.compute_list_dispatch(list,mini(1024,tiles.size()),ceili(float(tiles.size())/1024),1);rd.compute_list_end()
func release()->void:
 texture.texture_rd_rid=RID()
 for rid in [uniforms,buffer,pipeline,shader,target]:
  if rid.is_valid():rd.free_rid(rid)

var all_ready:=false
var all_count:=0
func refresh_all()->void:
 if not all_ready:
  var packed:=PackedInt32Array()
  for y in ceili(float(size)/16):
   for x in ceili(float(size)/16):packed.append(x);packed.append(y)
  all_count=packed.size()/2;var data:=packed.to_byte_array();capacity=data.size();buffer=rd.storage_buffer_create(capacity,data)
  var a:=RDUniform.new();a.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;a.binding=0;a.add_id(source)
  var b:=RDUniform.new();b.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;b.binding=1;b.add_id(target)
  var c:=RDUniform.new();c.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER;c.binding=2;c.add_id(buffer)
  uniforms=rd.uniform_set_create([a,b,c],shader,0);all_ready=true
 var reach:=Vector2(2.5*1.5/64.0,1.42*sqrt(3.0)*0.75/31.5)/extent*size
 var params:=PackedByteArray();params.resize(32);params.encode_float(0,reach.x);params.encode_float(4,reach.y);params.encode_u32(8,size);params.encode_u32(12,all_count);params.encode_u32(16,ceili(0.5*size/extent.x));params.encode_u32(20,ceili(0.5*size/extent.y))
 var list:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,uniforms,0);rd.compute_list_set_push_constant(list,params,32);rd.compute_list_dispatch(list,mini(1024,all_count),ceili(float(all_count)/1024),1);rd.compute_list_end()
