extends Node3D
# Shared cached cloud transmission; decorators retain source material vertex/fragment programs.
static var globals_registered:=false
var cloud_size_feet:=40.0
var fractal_mask:=true
var rectangle:ColorRect
var original_mask_shader=preload("res://cloud_mask.gdshader")
var fractal_mask_shader=preload("res://cloud_fractal_mask.gdshader")
var shafts:Node3D
var lighting:Node3D
var viewport:SubViewport
var last_sharpness:=-1.
var last_opacity:=-1.
var mask:ShaderMaterial
var materials:Node
var coverage:=0.
var wind:=.5
var drift:=Vector2.ZERO
var origin:=Vector2.ZERO
var last_direction:=Vector3.ZERO
var last_coverage:=-1.
var bake_count:=0
var dirty_delay:=0.
var pending_bake:=false
func prepare(owner_light:Node3D)->void:
 lighting=owner_light
 var data:=FileAccess.get_file_as_bytes("res://generated/clouds/density.bin")
 var images:Array[Image]=[]
 for z in 64:images.append(Image.create_from_data(64,64,false,Image.FORMAT_RGB8,data.slice(z*64*64*3,(z+1)*64*64*3)))
 var volume:=ImageTexture3D.new();assert(volume.create(Image.FORMAT_RGB8,64,64,64,false,images)==OK)
 viewport=SubViewport.new();viewport.size=Vector2i(256,256);viewport.disable_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(viewport)
 rectangle=ColorRect.new();rectangle.size=Vector2(256,256)
 mask=ShaderMaterial.new();mask.shader=load("res://cloud_mask.gdshader");mask.set_shader_parameter("density_volume",volume);mask.set_shader_parameter("cloud_size",128.);mask.set_shader_parameter("pattern_offset",Vector3(3.17,1.43,7.91));rectangle.material=mask
 viewport.add_child(rectangle)
 var energy=ImageTexture.create_from_image(Image.create_from_data(128,128,false,Image.FORMAT_RF,FileAccess.get_file_as_bytes("res://generated/clouds/dfg-energy.bin")))
 var globals={"combat_cloud_dfg":RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,"combat_cloud_mask":RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,"combat_cloud_drift":RenderingServer.GLOBAL_VAR_TYPE_VEC2,"combat_cloud_sun":RenderingServer.GLOBAL_VAR_TYPE_VEC3,"combat_cloud_enabled":RenderingServer.GLOBAL_VAR_TYPE_BOOL}
 var defaults={"combat_cloud_dfg":energy,"combat_cloud_mask":viewport.get_texture(),"combat_cloud_drift":Vector2.ZERO,"combat_cloud_sun":Vector3.UP,"combat_cloud_enabled":false}
 for key in globals:
  if not globals_registered:RenderingServer.global_shader_parameter_add(key,globals[key],defaults[key])
  else:RenderingServer.global_shader_parameter_set(key,defaults[key])
 globals_registered=true
 materials=preload("res://cloud_materials.gd").new();add_child(materials);materials.prepare(lighting.get_parent())
 shafts=preload("res://cloud_shafts.gd").new();add_child(shafts);shafts.prepare(self)
 set_fractal_mask(true)
func set_cloud_size_feet(value:float)->void:
 if not is_finite(value):return
 cloud_size_feet=clampf(value,10.,200.)
 pending_bake=true;dirty_delay=.12

func set_fractal_mask(enabled:bool)->void:
 fractal_mask=enabled
 mask.shader=fractal_mask_shader if enabled else original_mask_shader
 var resolution:=512 if enabled else 256
 viewport.size=Vector2i(resolution,resolution);rectangle.size=Vector2(resolution,resolution)
 pending_bake=true;dirty_delay=0.
 if is_instance_valid(lighting):
  coverage=lighting.cloud_cover if not lighting.meadow_reference else 0.
  rebuild(lighting.sun.global_basis.z.normalized());pending_bake=false

func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Clouds / mask update",stamp)

func _profiled_process(delta:float)->void:
 coverage=lighting.cloud_cover if not lighting.meadow_reference else 0.
 var direction:Vector3=lighting.sun.global_basis.z.normalized()
 var active:=coverage>0. and direction.y>.12
 RenderingServer.global_shader_parameter_set("combat_cloud_enabled",active)
 materials.set_active(active)
 if not is_equal_approx(last_opacity,lighting.cloud_opacity) or not is_equal_approx(last_sharpness,lighting.cloud_sharpness) or not is_equal_approx(last_coverage,coverage) or direction.distance_squared_to(last_direction)>.000001:
  last_coverage=coverage;last_direction=direction;last_sharpness=lighting.cloud_sharpness;last_opacity=lighting.cloud_opacity
  pending_bake=true;dirty_delay=.12
 if pending_bake:
  dirty_delay-=delta
  if dirty_delay<=0. or bake_count==0:rebuild(direction);pending_bake=false
 if not active:return
 if wind>0.:
  drift+=Vector2(.8,.6)*wind*2.*delta/256.
  if maxf(absf(drift.x),absf(drift.y))>.12:
   origin+=drift*256.;drift=Vector2.ZERO;rebuild(direction)
  RenderingServer.global_shader_parameter_set("combat_cloud_drift",drift)
func rebuild(direction:Vector3)->void:
 mask.set_shader_parameter("coverage",coverage);mask.set_shader_parameter("sun_direction",direction);mask.set_shader_parameter("weather_origin",origin)
 RenderingServer.global_shader_parameter_set("combat_cloud_sun",direction)
 mask.set_shader_parameter("cloud_sharpness",lighting.cloud_sharpness)
 mask.set_shader_parameter("cloud_opacity",lighting.cloud_opacity)
 if fractal_mask:mask.set_shader_parameter("cloud_scale",cloud_size_feet*.3048)
 viewport.render_target_update_mode=SubViewport.UPDATE_ONCE;bake_count+=1

func _exit_tree()->void:
 RenderingServer.global_shader_parameter_set("combat_cloud_enabled",false)
