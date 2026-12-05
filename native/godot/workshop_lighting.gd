extends RefCounted
# The browser Workshop uses ambient sun plus hemisphere sky, not a directional sun.
static var cache:Dictionary={}
static var profile:Dictionary={}
static func config()->Dictionary:
 if profile.is_empty():profile=JSON.parse_string(FileAccess.get_file_as_string("res://workshop-lighting.json"))
 return profile
static func environment(background:Color)->WorldEnvironment:
 var world:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=background
 env.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED;env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
 env.tonemap_mode=Environment.TONE_MAPPER_ACES;env.tonemap_exposure=config().exposure;world.environment=env;return world
static func apply(root:Node3D):
 for mesh in root.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null:continue
  for surface in mesh.mesh.get_surface_count():
   var current=mesh.get_active_material(surface)
   if current is ShaderMaterial and current.get_meta("workshop_noon",false):continue
   var source=current.get_meta("workshop_source",null) if current is ShaderMaterial else current
   if not source is StandardMaterial3D or source.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:continue
   var tone:=Vector3(0,1,1)
   if current is ShaderMaterial:tone=current.get_shader_parameter("tone")
   var key:=str(source.get_instance_id())+str(tone)
   if not cache.has(key):
    var material=preload("res://workshop_appearance.gd").material(source,{"hue":rad_to_deg(tone.x),"contrast":tone.y,"brightness":tone.z}).duplicate()
    var shader:=Shader.new();var code:String=material.shader.code
    code=code.replace("diffuse_burley, specular_schlick_ggx","unshaded")
    var values:=config()
    var lighting:="""
 vec3 n=normalize(NORMAL);
 if(normal_enabled){vec3 tex=texture(normal_map,UV).xyz*2.0-1.0;tex.xy*=normal_depth;n=normalize(TANGENT*tex.x+BINORMAL*tex.y+n*tex.z);}
 if(!FRONT_FACING)n=-n;
 vec3 world_n=normalize(mat3(INV_VIEW_MATRIX)*n);
 vec3 irradiance=SUN_COLOR*SUN_ENERGY+mix(GROUND_COLOR,SKY_COLOR,world_n.y*.5+.5)*SKY_ENERGY;
 vec3 diffuse=ALBEDO*(1.0* (1.0-min(METALLIC,.1)))*irradiance/3.141592653589793;
 if(ao_enabled)diffuse*=dot(texture(ao_map,UV),ao_channel);
 float peak=max(diffuse.r,max(diffuse.g,diffuse.b));
 if(peak>.6)diffuse*=((.6+.6*(peak-.6)/peak)/peak);
 ALBEDO=diffuse;
"""
    for pair in [["SUN_COLOR",values.sun],["SKY_COLOR",values.sky],["GROUND_COLOR",values.ground]]:
     var v:Array=pair[1];lighting=lighting.replace(pair[0],"vec3(%.9f,%.9f,%.9f)"%[v[0],v[1],v[2]])
    lighting=lighting.replace("SUN_ENERGY",str(values.sunEnergy)).replace("SKY_ENERGY",str(values.skyEnergy))
    code=code.replace("// ALPHA_MODE",lighting+"\n// ALPHA_MODE") if code.contains("// ALPHA_MODE") else code.insert(code.rfind("}"),lighting)
    shader.code=code;material.shader=shader;material.set_meta("workshop_source",source);material.set_meta("workshop_noon",true)
    cache[key]=material
   if mesh.material_override!=null:mesh.material_override=cache[key]
   else:mesh.set_surface_override_material(surface,cache[key])
