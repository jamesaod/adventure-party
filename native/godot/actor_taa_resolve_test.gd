extends SceneTree
func texture(rd:RenderingDevice,image:Image,format:int)->RID:
 var fmt=RDTextureFormat.new();fmt.width=image.get_width();fmt.height=image.get_height();fmt.format=format;fmt.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
 return rd.texture_create(fmt,RDTextureView.new(),[image.get_data()])
func u(binding:int,type:int,ids:Array)->RDUniform:
 var uniform=RDUniform.new();uniform.binding=binding;uniform.uniform_type=type
 for id in ids:uniform.add_id(id)
 return uniform
func _initialize():
 var rd=RenderingServer.create_local_rendering_device()
 var source=RDShaderSource.new();source.source_compute=FileAccess.get_file_as_string("C:/Users/james/Tools/GodotJS-upgrade-4.7.2/godot/servers/rendering/renderer_rd/shaders/effects/taa_resolve.glsl").replace("#[compute]","").replace("#VERSION_DEFINES","")
 var spirv=rd.shader_compile_spirv_from_source(source)
 assert(spirv.compile_error_compute.is_empty(),spirv.compile_error_compute)
 var shader=rd.shader_create_from_spirv(spirv);var pipeline=rd.compute_pipeline_create(shader)
 var current=Image.create(32,32,false,Image.FORMAT_RGBAH);var history=current.duplicate()
 var depth=Image.create(32,32,false,Image.FORMAT_RF);depth.fill(Color(.5,0,0))
 var velocity=Image.create(32,32,false,Image.FORMAT_RGH);velocity.fill(Color(0,0,0))
 var mask=Image.create(32,32,false,Image.FORMAT_R8)
 for y in 32:
  for x in 32:
   var value=.1 if (x+y)%2==0 else .9
   current.set_pixel(x,y,Color(value,value,value,1));history.set_pixel(x,y,Color(1.-value,1.-value,1.-value,1));mask.set_pixel(x,y,Color(1. if x<16 else 0.,0,0))
 var input=texture(rd,current,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
 var old=texture(rd,history,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
 var z=texture(rd,depth,RenderingDevice.DATA_FORMAT_R32_SFLOAT)
 var speed=texture(rd,velocity,RenderingDevice.DATA_FORMAT_R16G16_SFLOAT)
 var cleanup=texture(rd,mask,RenderingDevice.DATA_FORMAT_R8_UNORM)
 var output=texture(rd,current,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
 var sampler=rd.sampler_create(RDSamplerState.new())
 var uniforms:Array[RDUniform]=[u(0,RenderingDevice.UNIFORM_TYPE_IMAGE,[input]),u(1,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,z]),u(2,RenderingDevice.UNIFORM_TYPE_IMAGE,[speed]),u(3,RenderingDevice.UNIFORM_TYPE_IMAGE,[speed]),u(4,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,old]),u(5,RenderingDevice.UNIFORM_TYPE_IMAGE,[output]),u(6,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,[sampler,cleanup])]
 var set_id=rd.uniform_set_create(uniforms,shader,0)
 var params=PackedFloat32Array([32.,32.,2.5,1.]).to_byte_array();params.append_array(PackedInt32Array([1,0,0,0]).to_byte_array())
 var list=rd.compute_list_begin();rd.compute_list_bind_compute_pipeline(list,pipeline);rd.compute_list_bind_uniform_set(list,set_id,0);rd.compute_list_set_push_constant(list,params,32);rd.compute_list_dispatch(list,4,4,1);rd.compute_list_end();rd.submit();rd.sync()
 var result=Image.create_from_data(32,32,false,Image.FORMAT_RGBAH,rd.texture_get_data(output,0))
 var error=0.;var accumulated=0.
 for y in range(4,28):
  for x in range(4,28):
   var delta=abs(result.get_pixel(x,y).r-current.get_pixel(x,y).r)
   if x<16:error=maxf(error,delta)
   else:accumulated+=delta
 assert(error<.002 and accumulated>1.)
 print("ACTOR_TAA_RESOLVE_PASS full mask returns current frame; unmasked pixels retain history; max error=",error," unmasked difference=",accumulated)
 for rid in [input,old,z,speed,cleanup,output,sampler,shader]:rd.free_rid(rid)
 rd.free();quit()
