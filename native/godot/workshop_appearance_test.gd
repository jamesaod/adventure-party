extends SceneTree
func _initialize():call_deferred("run")
func run():
 var viewport:=SubViewport.new();viewport.size=Vector2i(64,64);viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;viewport.own_world_3d=true;root.add_child(viewport)
 var world:=Node3D.new();viewport.add_child(world)
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2;camera.position.z=3;world.add_child(camera)
 var mesh:=MeshInstance3D.new();mesh.mesh=QuadMesh.new();world.add_child(mesh)
 var original:=StandardMaterial3D.new();original.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;original.albedo_color=Color(0.3,0.45,0.6);original.roughness=0.37;original.metallic=0.2
 var worst:=0.0
 for hue in [-90.0,0.0,75.0]:
  var tone:Dictionary={"hue":hue,"contrast":0.8,"brightness":1.2}
  var m=preload("res://workshop_appearance.gd").material(original,tone);mesh.material_override=m
  assert(m.get_shader_parameter("roughness_value")==original.roughness)
  for i in 6:await process_frame
  await RenderingServer.frame_post_draw
  var actual:=viewport.get_texture().get_image().get_pixel(32,32).srgb_to_linear()
  var rgb:=original.albedo_color.srgb_to_linear();var c:=cos(deg_to_rad(hue));var s:=sin(deg_to_rad(hue));var v:=Vector3(rgb.r,rgb.g,rgb.b)
  var expected:=Vector3(v.dot(Vector3(.213+.787*c-.213*s,.715-.715*c-.715*s,.072-.072*c+.928*s)),v.dot(Vector3(.213-.213*c+.143*s,.715+.285*c+.140*s,.072-.072*c-.283*s)),v.dot(Vector3(.213-.213*c-.787*s,.715-.715*c+.715*s,.072+.928*c+.072*s)))
  expected=((expected-Vector3.ONE*.5)*.8+Vector3.ONE*.5).max(Vector3.ZERO)*1.2
  worst=maxf(worst,Vector3(actual.r,actual.g,actual.b).distance_to(expected))
 assert(worst<0.025,str(worst))
 var wet=preload("res://water_effects.gd").new();world.add_child(wet)
 var submerged=wet.wet_material(mesh.material_override)
 assert(submerged is ShaderMaterial and submerged.next_pass!=null)
 assert(submerged.get_shader_parameter("tone")==mesh.material_override.get_shader_parameter("tone"))
 print("WORKSHOP_APPEARANCE_PASS: GPU/source linear color error=",worst,"; material properties and wet pass retained")
 viewport.free();quit()
