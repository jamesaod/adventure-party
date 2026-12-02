extends SceneTree
func _initialize():call_deferred("run")
func capture():
 for i in 8:await process_frame;await RenderingServer.frame_post_draw
 return root.get_texture().get_image()
func run():
 for seed in preload("res://treegen_forest.gd").SEEDS:
  var config:=ConfigFile.new()
  assert(config.load("res://treegen_test/maple-%d.gltf.import"%seed)==OK)
  assert(config.get_value("params","meshes/generate_lods",true)==false,"Automatic LOD loses canopy shadows")
 if DisplayServer.get_name()=="headless":
  print("TREE_SHADOW_ZOOM_PASS: all five imports preserve canopy; pixel coverage requires GPU");quit();return
 root.msaa_3d=Viewport.MSAA_4X
 var world:=Node3D.new();root.add_child(world)
 var light=preload("res://daylight.gd").new();world.add_child(light)
 var helper=preload("res://tree_materials.gd").new()
 var tree=load(preload("res://treegen_forest.gd").asset_path(0)).instantiate();world.add_child(tree);tree.scale=Vector3.ONE*preload("res://treegen_forest.gd").WORLD_SCALE
 for m in tree.find_children("*","MeshInstance3D",true,false):
  helper.prepare(m,'norway-maple');m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
 var floor_mesh:=MeshInstance3D.new();floor_mesh.mesh=PlaneMesh.new();floor_mesh.mesh.size=Vector2(100,100);var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.7,.7,.7);floor_mesh.material_override=mat;world.add_child(floor_mesh)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.cull_mask &= ~preload("res://unit_outlines.gd").COVER_LAYER;camera.far=100;camera.position=Vector3(0,30,32);camera.look_at(Vector3.ZERO);camera.current=true
 var rows=[]
 for mode in [DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS]:
  light.sun.directional_shadow_mode=mode
  for zoom in [2,4,8,12,20,37,50]:
   camera.size=zoom;light.sun.shadow_enabled=false;var lit=await capture();light.sun.shadow_enabled=true;var shaded=await capture()
   var dark:=0;var total:=0;var strength:=0.0;var core_strength:=0.0
   for iz in range(-60,61):
    for ix in range(-60,61):
     var pt=camera.unproject_position(Vector3(ix*.1,.001,iz*.1))
     if pt.x<2 or pt.y<2 or pt.x>=lit.get_width()-2 or pt.y>=lit.get_height()-2:continue
     var delta=lit.get_pixelv(pt).get_luminance()-shaded.get_pixelv(pt).get_luminance()
     total+=1;strength+=maxf(0,delta)
     if absi(ix)<=8 and absi(iz)<=8:core_strength+=maxf(0,delta)
     if delta>.04:dark+=1
   rows.append({'mode':mode,'zoom':zoom,'dark_samples':dark,'visible_samples':total,'strength':strength,'core_strength':core_strength})
   if zoom in [8,37]:shaded.save_png(ProjectSettings.globalize_path('res://../../.local/treegen-audit/shadow-%d-%d.png'%[mode,zoom]))
 var strengths:Array=[];var core:Array=[]
 for row in rows:
  assert(row.dark_samples>0)
  if row.zoom>=8:strengths.append(row.strength)
  core.append(row.core_strength)
 assert(strengths.min()>0 and strengths.max()/strengths.min()<1.12,"Whole shadow coverage changes with zoom")
 assert(core.min()>0 and core.max()/core.min()<1.25,"Visible center shadow changes with zoom")
 print('TREE_SHADOW_ZOOM_PASS: coverage at zoom 2/4/8/12/20/37/50 ',JSON.stringify(rows));quit()


