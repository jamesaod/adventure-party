extends Node3D
## One shared silhouette pass; reuse the actors' actual skeletons and immutable meshes.
const MASK_SHADER=preload("res://unit_outline_mask.gdshader")
const MASK_LAYER=1<<19
const COVER_LAYER=1<<18
var cover_viewport:SubViewport
var cover_camera:Camera3D
static func register_cover(source:MeshInstance3D,cache:Dictionary={})->void:
 if source.has_node("OutlineCover"):return
 var proxy:=MeshInstance3D.new();proxy.name="OutlineCover";proxy.mesh=source.mesh;proxy.layers=COVER_LAYER
 proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 source.add_child(proxy)
 for surface in source.mesh.get_surface_count():
  var original=source.mesh.surface_get_material(surface)
  var key:=str(source.mesh.resource_path,"/",surface)
  if cache.has(key):
   proxy.set_surface_override_material(surface,cache[key]);continue
  var mask:=ShaderMaterial.new();mask.shader=MASK_SHADER
  if original is StandardMaterial3D and original.albedo_texture!=null:
   mask.set_shader_parameter("artwork",original.albedo_texture);mask.set_shader_parameter("cutout",original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED);mask.set_shader_parameter("threshold",original.alpha_scissor_threshold)
  proxy.set_surface_override_material(surface,mask)
  cache[key]=mask
var cleanup_falling:=false
var view:Node3D
var viewport:SubViewport
var camera:Camera3D
var material:ShaderMaterial
var proxies:Array=[]
var composite:MeshInstance3D
func prepare(owner:Node3D)->void:
 view=owner
 # Movement tweens run after node processing. Copy the final pose and camera together.
 RenderingServer.frame_pre_draw.connect(_sync_before_draw)
 viewport=SubViewport.new();viewport.name="UnitSilhouetteViewport";viewport.transparent_bg=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 viewport.msaa_3d=Viewport.MSAA_4X
 viewport.world_3d=view.get_world_3d();add_child(viewport)
 camera=Camera3D.new();camera.cull_mask=MASK_LAYER;viewport.add_child(camera);camera.current=true
 var environment:=Environment.new();environment.background_mode=Environment.BG_CLEAR_COLOR;environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR;camera.environment=environment
 view.camera.cull_mask &= ~(MASK_LAYER|COVER_LAYER)
 cover_viewport=SubViewport.new();cover_viewport.name="OutlineCoverViewport";cover_viewport.transparent_bg=true
 cover_viewport.world_3d=view.get_world_3d();cover_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(cover_viewport)
 cover_camera=Camera3D.new();cover_camera.cull_mask=COVER_LAYER;cover_camera.environment=environment;cover_viewport.add_child(cover_camera);cover_camera.current=true
 var quad:=MeshInstance3D.new();composite=quad;var mesh:=QuadMesh.new();mesh.size=Vector2(2,2);quad.mesh=mesh
 quad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;quad.extra_cull_margin=16384
 material=ShaderMaterial.new();material.shader=load("res://unit_outline_composite.gdshader");material.set_shader_parameter("silhouettes",viewport.get_texture());material.render_priority=100
 material.set_shader_parameter("cover_depth",cover_viewport.get_texture())
 quad.material_override=material;view.camera.add_child(quad);quad.position.z=-1
 for unit_index in view.controller.state.units.size():
  var unit:Dictionary=view.controller.state.units[unit_index]
  var actor=view.views[unit.id]
  for source in actor.find_children("*","MeshInstance3D",true,false):
   if not source.mesh:continue
   if source.name=="FlailChain":continue
   var proxy:=MeshInstance3D.new();proxy.name="OutlineProxy";proxy.mesh=source.mesh;proxy.skin=source.skin;proxy.layers=MASK_LAYER;proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   add_child(proxy);proxy.global_transform=source.global_transform
   if source.skin!=null:proxy.skeleton=source.get_node(source.skeleton).get_path()
   for surface in source.mesh.get_surface_count():
    var original=source.mesh.surface_get_material(surface)
    var mask:=ShaderMaterial.new();mask.shader=MASK_SHADER;mask.set_shader_parameter("faction",0.0 if unit.team=="friendly" else 1.0)
    if original is StandardMaterial3D and original.albedo_texture!=null:
     mask.set_shader_parameter("artwork",original.albedo_texture);mask.set_shader_parameter("cutout",original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED);mask.set_shader_parameter("threshold",original.alpha_scissor_threshold)
    proxy.set_surface_override_material(surface,mask)
   proxies.append({"source":weakref(source),"actor":weakref(actor),"proxy":proxy})
 sync()
func sync()->void:
 var has_silhouettes:=false
 for record in proxies:
  var source=record.source.get_ref()
  var actor=record.actor.get_ref()
  var falling=is_instance_valid(actor) and actor.action=="death" and not actor.settled_death
  var cleanup_only=cleanup_falling and falling
  record.proxy.visible=is_instance_valid(source) and is_instance_valid(actor) and (actor.action!="death" or cleanup_only) and source.is_visible_in_tree()
  if record.get("cleanup_only",false)!=cleanup_only:
   record.cleanup_only=cleanup_only
   for surface in record.proxy.mesh.get_surface_count():record.proxy.get_surface_override_material(surface).set_shader_parameter("cleanup_only",cleanup_only)
  if record.proxy.visible:
   has_silhouettes=true
   record.proxy.global_transform=source.global_transform
   record.proxy.force_update_transform()
 composite.visible=has_silhouettes
 if not has_silhouettes:
  # Clear once before sleeping: TAA cleanup also consumes the silhouette texture.
  # UPDATE_ONCE disables itself after drawing, even if sync runs several times.
  for target in [viewport,cover_viewport]:
   if target.render_target_update_mode==SubViewport.UPDATE_ALWAYS:
    target.render_target_update_mode=SubViewport.UPDATE_ONCE
  return
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 cover_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 var size:=Vector2i(view.get_viewport().get_visible_rect().size)
 if viewport.size!=size:viewport.size=size
 if cover_viewport.size!=size:cover_viewport.size=size
 material.set_shader_parameter("pixels",Vector2(0.5/maxi(1,size.x),0.5/maxi(1,size.y)))
 camera.global_transform=view.camera.global_transform;camera.projection=view.camera.projection;camera.size=view.camera.size;camera.near=view.camera.near;camera.far=view.camera.far;camera.keep_aspect=view.camera.keep_aspect
 cover_camera.global_transform=camera.global_transform;cover_camera.projection=camera.projection;cover_camera.size=camera.size;cover_camera.near=camera.near;cover_camera.far=camera.far;cover_camera.keep_aspect=camera.keep_aspect
 camera.force_update_transform()
 cover_camera.force_update_transform()

func _exit_tree()->void:
 if RenderingServer.frame_pre_draw.is_connected(_sync_before_draw):
  RenderingServer.frame_pre_draw.disconnect(_sync_before_draw)

func _sync_before_draw()->void:
 if not is_instance_valid(view) or not view.is_inside_tree() or view.is_queued_for_deletion():return
 var stamp:int=preload("res://combat_profiler.gd").start()
 sync()
 preload("res://combat_profiler.gd").finish("Units / outline sync",stamp)
