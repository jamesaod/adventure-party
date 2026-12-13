extends Node
# Encounter-owned, cached decorators. The original fragment/vertex source and uniforms survive.
static var current:WeakRef
var converted:Dictionary={}
var shaders:Dictionary={}
var pending:Array=[]
var requested:Dictionary={}
var inspect_source:Material
var active:=false
var root_view:Node
var wait:=0.
var conversions:=0
func prepare(view:Node)->void:
 current=weakref(self)
 root_view=view;add_to_group("_native_shader_source_visualizer")
static func resolve(source:Material)->Material:
 var manager=current.get_ref() if current!=null else null
 return manager.decorate(source) if is_instance_valid(manager) and manager.active else source
func decorate(source:Material)->Material:
 if source==null:return null
 if source.has_meta("cloud_original") or source.has_meta("cloud_original_shader"):return source
 var id:=source.get_instance_id()
 if converted.has(id):return converted[id]
 if source is ShaderMaterial:
  if "unshaded" in source.shader.code:return source
  return convert_material(source,source.shader.get_rid())
 if source is BaseMaterial3D and source.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED:
  if not requested.has(id):requested[id]=true;pending.append(source)
 return source
func convert_material(source:Material,rid:RID)->Material:
 var code:String=RenderingServer.shader_get_code(rid)
 if "unshaded" in code or not "void fragment()" in code:return source
 var patched:Shader
 if shaders.has(code):patched=shaders[code]
 else:
  var start:=code.find("void fragment()")
  var opening:=code.find("{",start);var depth:=1;var end:=opening+1
  while end<code.length() and depth>0:
   if code[end]=="{":depth+=1
   elif code[end]=="}":depth-=1
   end+=1
  var extra="\n cloud_world_position=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;cloud_sun_view=normalize((VIEW_MATRIX*vec4(combat_cloud_sun,0.)).xyz);cloud_material_specular=SPECULAR;\n"
  var header="\n"
  if "diffuse_lambert_wrap" in code:header+="#define CLOUD_WRAP\n"
  elif not "diffuse_lambert" in code:header+="#define CLOUD_BURLEY\n"
  if "specular_disabled" in code:header+="#define CLOUD_NO_SPECULAR\n"
  header+="#include \"res://cloud_light.gdshaderinc\"\n"
  var decorated_code:String=code.substr(0,end-1)+extra+code.substr(end-1)
  var insert:=decorated_code.find(";")+1
  decorated_code=decorated_code.substr(0,insert)+header+decorated_code.substr(insert)
  patched=Shader.new();patched.code=decorated_code;shaders[code]=patched
 var parameters:Dictionary={}
 for param in RenderingServer.get_shader_parameter_list(rid):
  var value=source.get_shader_parameter(param.name) if source is ShaderMaterial else RenderingServer.material_get_param(source.get_rid(),param.name)
  if value is RID:
   for property in source.get_property_list():
    if property.type!=TYPE_OBJECT:continue
    var resource=source.get(property.name)
    if resource is Texture and resource.get_rid()==value:value=resource;break
  if value!=null:parameters[param.name]=value
 var material:ShaderMaterial
 if source is ShaderMaterial:
  material=source;material.set_meta("cloud_original_shader",source.shader)
 else:
  material=ShaderMaterial.new();material.render_priority=source.render_priority;material.next_pass=source.next_pass
 material.shader=patched
 for param in parameters:material.set_shader_parameter(param,parameters[param])
 for key in source.get_meta_list():material.set_meta(key,source.get_meta(key))
 if not source is ShaderMaterial:material.set_meta("cloud_original",source)
 converted[source.get_instance_id()]=material;conversions+=1
 return material
func _inspect_shader(rid:RID)->void:
 if inspect_source==null:return
 convert_material(inspect_source,rid);inspect_source=null;wait=0.
func restore(source:Material)->Material:
 if source.has_meta("cloud_original_shader"):
  source.shader=source.get_meta("cloud_original_shader");source.remove_meta("cloud_original_shader");converted.erase(source.get_instance_id())
 return source.get_meta("cloud_original",source)
func refresh()->void:
 if active and is_instance_valid(root_view.get("outdoor_view")):
  var effects=root_view.outdoor_view.water_effects
  if is_instance_valid(effects):
   for wet in effects.material_cache.values():decorate(wet)
 for node in root_view.find_children("*","GeometryInstance3D",true,false):
  if node.material_override!=null:
   var source:Material=node.material_override
   node.material_override=decorate(source) if active else restore(source)
  elif node is MeshInstance3D and node.mesh!=null:
   for i in node.mesh.get_surface_count():
    var source:Material=node.get_active_material(i)
    if source:node.set_surface_override_material(i,decorate(source) if active else restore(source))
  elif node is MultiMeshInstance3D and node.multimesh!=null and node.multimesh.mesh!=null:
   # Grass materials are shared by their mesh surfaces.
   for i in node.multimesh.mesh.get_surface_count():
    var source:Material=node.multimesh.mesh.surface_get_material(i)
    if source:node.multimesh.mesh.surface_set_material(i,decorate(source) if active else restore(source))
func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Clouds / material updates",stamp)

func _profiled_process(delta:float)->void:
 if inspect_source==null and not pending.is_empty():inspect_source=pending.pop_front();inspect_source.inspect_native_shader_code()
 wait-=delta
 if wait<=0. and active:refresh();wait=1.
func set_active(enabled:bool)->void:
 if active==enabled:return
 active=enabled;refresh();wait=1.

func _exit_tree()->void:
 if current!=null and current.get_ref()==self:current=null
 for material in converted.values():
  if material.has_meta("cloud_original_shader"):restore(material)
