extends RefCounted
static var cache:Dictionary={}
static func channel(index:int)->Vector4:
 if index==4:return Vector4(0.333333,0.333333,0.333333,0)
 var v:=Vector4.ZERO;v[clampi(index,0,3)]=1.0;return v
static func material(original:StandardMaterial3D,tone:Dictionary)->Material:
 var key:=str(original.get_instance_id())+JSON.stringify(tone)
 if cache.has(key):return cache[key]
 var shader:=Shader.new();var code:String=load("res://workshop_tone.gdshader").code
 code=code.replace("cull_back",["cull_back","cull_front","cull_disabled"][original.cull_mode])
 if original.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:code=code.replace("diffuse_burley","unshaded")
 if original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:code=code.replace("// ALPHA_MODE","ALPHA=color.a; ALPHA_SCISSOR_THRESHOLD=cutoff;")
 elif original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:code=code.replace("// ALPHA_MODE","ALPHA=color.a; ALPHA_HASH_SCALE="+str(original.alpha_hash_scale)+";")
 elif original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:code=code.replace("// ALPHA_MODE","ALPHA=color.a;")
 if original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:code=code.replace("specular_schlick_ggx","specular_schlick_ggx, depth_prepass_alpha")
 shader.code=code
 var m:=ShaderMaterial.new();m.shader=shader;m.render_priority=original.render_priority;m.next_pass=original.next_pass
 var values:Dictionary={"base_color":original.albedo_color,"base_map":original.albedo_texture,"tone":Vector3(deg_to_rad(float(tone.get("hue",0))),tone.get("contrast",1),tone.get("brightness",1)),"uv_scale":original.uv1_scale,"uv_offset":original.uv1_offset,"vertex_color":original.vertex_color_use_as_albedo,"vertex_srgb":original.vertex_color_is_srgb,"roughness_value":original.roughness,"metallic_value":original.metallic,"specular_value":original.metallic_specular,"roughness_map":original.roughness_texture,"metallic_map":original.metallic_texture,"roughness_channel":channel(original.roughness_texture_channel),"metallic_channel":channel(original.metallic_texture_channel),"normal_enabled":original.normal_enabled,"normal_map":original.normal_texture,"normal_depth":original.normal_scale,"ao_enabled":original.ao_enabled,"ao_map":original.ao_texture,"ao_channel":channel(original.ao_texture_channel),"ao_light":original.ao_light_affect,"emission_enabled":original.emission_enabled,"emission_map":original.emission_texture,"emission_color":original.emission,"emission_energy":original.emission_energy_multiplier,"emission_multiply":original.emission_operator==BaseMaterial3D.EMISSION_OP_MULTIPLY,"cutoff":original.alpha_scissor_threshold}
 for name in values:
  if values[name]!=null:m.set_shader_parameter(name,values[name])
 m.set_meta("workshop_cutout",original.albedo_texture);m.set_meta("workshop_cutoff",original.alpha_scissor_threshold if original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.01)
 if cache.size()>=128:cache.erase(cache.keys()[0])
 cache[key]=m;return m
# Only replace constant roughness. A packed texture may still contain
# authored metallic or occlusion detail in its other channels.
static func uniform_roughness(original:StandardMaterial3D)->bool:
 var texture:=original.roughness_texture
 if texture==null:return false
 var image:=texture.get_image()
 if image==null or image.is_empty():return false
 if image.is_compressed() and image.decompress()!=OK:return false
 var mask:=channel(original.roughness_texture_channel)
 var sample:=image.get_pixel(0,0)
 for y in image.get_height():
  for x in image.get_width():
   var c:=image.get_pixel(x,y)-sample
   if absf(Vector4(c.r,c.g,c.b,c.a).dot(mask))>.00001:return false
 return true

static func combat_finish(original:StandardMaterial3D)->StandardMaterial3D:
 var key:="combat_finish_"+str(original.get_instance_id())
 if cache.has(key):return cache[key]
 var result:=original
 if uniform_roughness(original):
  result=original.duplicate()
  result.roughness_texture=null
  result.roughness=.85
  result.metallic_specular=.15
  result.set_meta("matte_original",original)
 if cache.size()>=128:cache.erase(cache.keys()[0])
 cache[key]=result
 return result

static func apply(model:Node3D,tone:Dictionary,combat:bool=false):
 var neutral:bool=float(tone.get("hue",0))==0 and float(tone.get("contrast",1))==1 and float(tone.get("brightness",1))==1
 for mesh in model.find_children("*","MeshInstance3D",true,false):
  var ancestor:Node=mesh
  var equipment:=false
  while ancestor!=model and ancestor!=null:
   if ancestor.get_meta("workshop_equipment",false):equipment=true;break
   ancestor=ancestor.get_parent()
  if equipment:continue
  for surface in mesh.mesh.get_surface_count():
   var source=mesh.get_active_material(surface)
   if source is ShaderMaterial and source.has_meta("workshop_source"):source=source.get_meta("workshop_source")
   if source is StandardMaterial3D:
    if combat and not source.has_meta("matte_original"):source=combat_finish(source)
    if neutral:mesh.set_surface_override_material(surface,source)
    else:
     var changed=material(source,tone);changed.set_meta("workshop_source",source);mesh.set_surface_override_material(surface,changed)
