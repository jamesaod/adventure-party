extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.msaa_3d=Viewport.MSAA_4X
 var world:=Node3D.new();root.add_child(world);world.add_child(preload("res://daylight.gd").new())
 var helper=preload("res://tree_materials.gd").new()
 for i in 5:
  var tree=load(preload("res://treegen_forest.gd").asset_path(i)).instantiate();world.add_child(tree)
  tree.scale=Vector3.ONE*preload("res://treegen_forest.gd").WORLD_SCALE;tree.position.x=(i-2)*6.5
  for m in tree.find_children("*","MeshInstance3D",true,false):helper.prepare(m,"norway-maple")
 var floor_mesh:=MeshInstance3D.new();floor_mesh.mesh=PlaneMesh.new();floor_mesh.mesh.size=Vector2(60,30)
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.32,.36,.25);floor_mesh.material_override=mat;world.add_child(floor_mesh)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.cull_mask &= ~preload("res://unit_outlines.gd").COVER_LAYER;camera.size=36;camera.far=100;camera.position=Vector3(0,16,24);camera.look_at(Vector3(0,3,0));camera.current=true
 for i in 24:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../.local/treegen-audit/godot-five.png"))
 print("TREEGEN_RENDER_PASS");quit()
