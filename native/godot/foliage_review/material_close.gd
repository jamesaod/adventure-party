extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.msaa_3d=Viewport.MSAA_4X
 var world:=Node3D.new();root.add_child(world)
 world.add_child(preload("res://daylight.gd").new())
 var helper=preload("res://tree_materials.gd").new()
 for i in 2:
  var file="res://foliage_review/material_before.gltf" if i==0 else "res://generated/outdoor/beech/tree.gltf"
  var tree=load(file).instantiate();world.add_child(tree);tree.scale=Vector3.ONE*0.01;tree.position.x=-4 if i==0 else 4
  for m in tree.find_children("*","MeshInstance3D",true,false):helper.prepare(m,"beech")
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.cull_mask &= ~preload("res://unit_outlines.gd").COVER_LAYER;camera.size=9;camera.far=100;camera.position=Vector3(0,8,25);camera.look_at(Vector3(0,6,0));camera.current=true
 for i in 12:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../.local/beech-material-r04/foliage-close.png"))
 print("BEECH_REVIEW_RENDER_PASS");quit()


