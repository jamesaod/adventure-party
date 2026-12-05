extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.msaa_3d=Viewport.MSAA_4X
 var world:=Node3D.new();root.add_child(world)
 world.add_child(preload("res://daylight.gd").new())
 var helper=preload("res://tree_materials.gd").new()
 for i in 2:
  var file="res://generated/outdoor/beech/tree.gltf" if i==0 else "res://foliage_review/revision02.gltf"
  var tree=load(file).instantiate();world.add_child(tree);tree.scale=Vector3.ONE*0.01;tree.position.x=-5 if i==0 else 5
  for m in tree.find_children("*","MeshInstance3D",true,false):
   helper.prepare(m,"beech")
   m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   for j in m.mesh.get_surface_count():
    var mat=m.get_surface_override_material(j)
    if mat is ShaderMaterial:mat.set_shader_parameter("has_normal",false)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=20;camera.far=100;camera.position=Vector3(0,12,25);camera.look_at(Vector3(0,4,0));camera.current=true
 for i in 12:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../.local/beech-foliage-r02/diagnose.png"))
 print("BEECH_REVIEW_RENDER_PASS");quit()

