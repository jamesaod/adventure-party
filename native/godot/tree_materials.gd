extends RefCounted
## Preserve exported artwork/material values; share encounter-owned overrides.
var materials: Dictionary={}
var cover_materials:Dictionary={}
func prepare(instance: MeshInstance3D,_species: String,_winter: bool=false) -> void:
 if instance.name=="OutlineCover":return
 preload("res://unit_outlines.gd").register_cover(instance,cover_materials)
 var source: Mesh=instance.mesh
 for surface in source.get_surface_count():
  var original: Material=source.surface_get_material(surface)
  if not original is StandardMaterial3D:continue
  var key:=str(original.get_instance_id())
  if not materials.has(key):
   if original.resource_name.begins_with("TreeGen leaf"):
    var leaf: StandardMaterial3D=original.duplicate()
    leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
    # Match the source Leaf Principled shader; use native tangent/back-face handling.
    leaf.metallic_specular=0.3
    # Thin-leaf light transmission, tinted by the same source artwork.
    leaf.backlight_enabled=true
    leaf.backlight=Color(0.3,0.3,0.3)
    leaf.backlight_texture=original.albedo_texture
    leaf.alpha_antialiasing_edge=maxf(0.0,leaf.alpha_scissor_threshold-0.02)
    leaf.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    leaf.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
    materials[key]=leaf
   elif original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
    var foliage:=ShaderMaterial.new();foliage.shader=load("res://tree_foliage.gdshader")
    foliage.set_shader_parameter("albedo_map",original.albedo_texture)
    foliage.set_shader_parameter("albedo_tint",original.albedo_color)
    foliage.set_shader_parameter("alpha_cutoff",original.alpha_scissor_threshold)
    foliage.set_shader_parameter("has_normal",original.normal_enabled and original.normal_texture!=null)
    if original.normal_texture:foliage.set_shader_parameter("normal_map",original.normal_texture)
    foliage.set_shader_parameter("normal_strength",original.normal_scale)
    foliage.set_shader_parameter("roughness",original.roughness)
    foliage.set_shader_parameter("specular",original.metallic_specular)
    materials[key]=foliage
   else:
    var bark: StandardMaterial3D=original.duplicate()
    bark.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    materials[key]=bark
  if materials[key] is StandardMaterial3D:
   var base:StandardMaterial3D=materials[key]
   var animated:=ShaderMaterial.new();animated.shader=load("res://tree_native_wind.gdshader")
   animated.set_shader_parameter("albedo_map",base.albedo_texture)
   animated.set_shader_parameter("albedo_tint",base.albedo_color)
   animated.set_shader_parameter("has_albedo",base.albedo_texture!=null)
   animated.set_shader_parameter("normal_map",base.normal_texture)
   animated.set_shader_parameter("normal_strength",base.normal_scale if base.normal_enabled else 0.0)
   animated.set_shader_parameter("roughness",base.roughness)
   animated.set_shader_parameter("specular",base.metallic_specular)
   animated.set_shader_parameter("metallic",base.metallic)
   animated.set_shader_parameter("alpha_cutoff",base.alpha_scissor_threshold if base.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
   animated.set_shader_parameter("backlight_tint",base.backlight if base.backlight_enabled else Color.BLACK)
   animated.set_shader_parameter("ao_map",base.ao_texture)
   animated.set_shader_parameter("has_ao",base.ao_enabled and base.ao_texture!=null)
   materials[key]=animated
  instance.set_surface_override_material(surface,materials[key])





