extends RefCounted
var rd:RenderingDevice
var shader:RID
var pipeline:RID
var terrain:RID
var sampler:RID
var tiles:Array=[]
var meshes:Array=[]
var ready:=false
var disposed:=false
var error:=""
var last_counts:Array=[]
# Optional diagnostic timestamps; disabled in normal gameplay.
var profile_enabled:=false
var profile_submit_ms:=0.0
func initialize(scenario:RID,image:Image,high:Mesh,low:Mesh,material:Material)->void:
 rd=RenderingServer.get_rendering_device();meshes=[high,low]
 var source:=RDShaderSource.new();source.source_compute=preload("res://fresh_grass_compute.gd").SOURCE
 var spirv=rd.shader_compile_spirv_from_source(source)
 error=spirv.compile_error_compute
 if not error.is_empty():push_error(error);return
 shader=rd.shader_create_from_spirv(spirv);pipeline=rd.compute_pipeline_create(shader)
 var fmt:=RDTextureFormat.new();fmt.width=image.get_width();fmt.height=image.get_height();fmt.format=RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
 fmt.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
 terrain=rd.texture_create(fmt,RDTextureView.new(),[image.get_data()])
 var state:=RDSamplerState.new();state.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR;state.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
 sampler=rd.sampler_create(state)
 for z in 6:
  for x in 6:
   var origin:=Vector2(-27+x*4,-4.2057714+z*4)
   var levels:Array=[]
   for level in 2:
    var mm:=RenderingServer.multimesh_create()
    RenderingServer.multimesh_allocate_data(mm,9216,RenderingServer.MULTIMESH_TRANSFORM_3D,false,true,true)
    RenderingServer.multimesh_set_mesh(mm,meshes[level].get_rid())
    RenderingServer.multimesh_set_custom_aabb(mm,AABB(Vector3(origin.x-3,-1,origin.y-3),Vector3(10,5,10)))
    var instance:=RenderingServer.instance_create();RenderingServer.instance_set_base(instance,mm);RenderingServer.instance_set_scenario(instance,scenario)
    RenderingServer.instance_geometry_set_material_override(instance,material.get_rid())
    RenderingServer.instance_geometry_set_cast_shadows_setting(instance,RenderingServer.SHADOW_CASTING_SETTING_OFF)
    RenderingServer.instance_set_visible(instance,false)
    var buffer:=RenderingServer.multimesh_get_buffer_rd_rid(mm)
    var command:=RenderingServer.multimesh_get_command_buffer_rd_rid(mm)
    var a:=RDUniform.new();a.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER;a.binding=0;a.add_id(buffer)
    var b:=RDUniform.new();b.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER;b.binding=1;b.add_id(command)
    var c:=RDUniform.new();c.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE;c.binding=2;c.add_id(sampler);c.add_id(terrain)
    var uniforms:=rd.uniform_set_create([a,b,c],shader,0)
    levels.append({"mm":mm,"instance":instance,"uniforms":uniforms,"command":command})
   tiles.append({"origin":origin,"levels":levels})
 ready=true
func dispatch(matrix:PackedFloat32Array,density:float,lod:int,visible:bool)->void:
 if not ready or disposed:return
 var submit_started:=Time.get_ticks_usec()
 if profile_enabled:rd.capture_timestamp("fresh_grass_begin")
 for tile in tiles:
  for i in 2:RenderingServer.instance_set_visible(tile.levels[i].instance,visible and i==lod)
  if not visible:continue
  var params:=matrix.duplicate();params.append_array(PackedFloat32Array([tile.origin.x,tile.origin.y,4,0,0,density,0,0,-27,-4.2057714,24,24]))
  var data:=params.to_byte_array()
  var list:=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,tile.levels[lod].uniforms,0)
  rd.compute_list_set_push_constant(list,data,data.size());rd.compute_list_dispatch(list,1,1,1)
  rd.compute_list_add_barrier(list)
  params[20]=1.0;data=params.to_byte_array()
  rd.compute_list_set_push_constant(list,data,data.size());rd.compute_list_dispatch(list,144,1,1);rd.compute_list_end()
 if profile_enabled:
  rd.capture_timestamp("fresh_grass_end")
  profile_submit_ms=(Time.get_ticks_usec()-submit_started)/1000.0
func inspect_counts()->void:
 if not ready or disposed:return
 last_counts=[]
 for tile in tiles:
  for level in tile.levels:last_counts.append(rd.buffer_get_data(level.command).decode_u32(4))
func release()->void:
 disposed=true
 if rd==null:return
 for tile in tiles:
  for level in tile.levels:
   rd.free_rid(level.uniforms);RenderingServer.free_rid(level.instance);RenderingServer.free_rid(level.mm)
   # Pinned 4.6.1 drops the indirect-command RID during MM destruction without freeing it.
   rd.free_rid(level.command)
 tiles.clear()
 for rid in [pipeline,shader,terrain,sampler]:
  if rid.is_valid():rd.free_rid(rid)
 ready=false;meshes.clear()
