extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.msaa_3d=Viewport.MSAA_4X
 var world:=Node3D.new();root.add_child(world)
 world.add_child(preload("res://daylight.gd").new())
 var helper=preload("res://tree_materials.gd").new()
 var trees:Array=[]
 for i in 2:
  var file="res://generated/outdoor/maple-broad/tree.gltf" if i==0 else "res://foliage_review/maple_revision01/tree.gltf"
  var tree=load(file).instantiate();world.add_child(tree);tree.scale=Vector3.ONE*(.18*240.0/210.0/64.0*1.5);tree.position.x=-2.8 if i==0 else 2.8
  for m in tree.find_children("*","MeshInstance3D",true,false):helper.prepare(m,"maple-broad")
  trees.append(tree)
 var floor_mesh:=MeshInstance3D.new();floor_mesh.mesh=PlaneMesh.new();floor_mesh.mesh.size=Vector2(40,40)
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.32,.36,.25);floor_mesh.material_override=mat;world.add_child(floor_mesh)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.cull_mask &= ~preload("res://unit_outlines.gd").COVER_LAYER;camera.size=13;camera.far=100;camera.position=Vector3(0,8,14);camera.look_at(Vector3(0,2,0));camera.current=true
 for angle in [0,90,180]:
  for tree in trees:tree.rotation.y=deg_to_rad(angle)
  for i in 12:await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../.local/maple-r01/compare-%d.png"%angle))
 print("MAPLE_R01_RENDER_PASS: three angles, production scale/materials/daylight");quit()
