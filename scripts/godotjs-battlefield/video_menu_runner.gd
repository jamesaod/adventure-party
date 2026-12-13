extends Node
var failures:=0
var checks:=0
func verify(ok:bool):
 checks+=1
 if not ok:failures+=1;push_error("Video menu verification failed check "+str(checks))
func _ready():call_deferred("run")
func key(hud):
 var e:=InputEventKey.new();e.keycode=KEY_ESCAPE;e.pressed=true;hud._input(e)
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false
 var menu=app.find_child("EscapeMenu",true,false);var hud=menu.hud
 verify(not menu.visible and hud.world.msaa_3d==Viewport.MSAA_8X)
 key(hud);verify(menu.visible and not view.is_processing_unhandled_input())
 menu.home.get_child(0).pressed.emit();verify(menu.video.visible and not menu.home.visible)
 var grass=app.find_child("VideoGrass",true,false);grass.button_pressed=false;verify(not view.outdoor_view.get_node("Grass").visible)
 grass.button_pressed=true;verify(view.outdoor_view.get_node("Grass").visible)
 var shadow=app.find_child("VideoShadows",true,false);shadow.button_pressed=false
 view.lighting.set_meadow_reference(true);verify(not view.lighting.sun.shadow_enabled)
 shadow.button_pressed=true;verify(view.lighting.sun.shadow_enabled)
 var detail=app.find_child("VideoShadowDetail",true,false)
 for i in 4:detail.select(i);detail.item_selected.emit(i);await get_tree().process_frame
 var aa=app.find_child("CombatMSAA",true,false)
 for expected in [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X]:
  aa.pressed.emit();verify(hud.world.msaa_3d==expected)
 var textured=app.find_child("VideoTexturedGrass",true,false)
 var ground=view.outdoor_view.ground_material
 verify(ground.shader.get_shader_uniform_list().any(func(u):return u.name=="textured_grass_normal"))
 textured.select(1);textured.item_selected.emit(1)
 verify(ground.get_shader_parameter("textured_grass")==true)
 for node in view.outdoor_view.get_node("Grass").get_children():
  if node is GeometryInstance3D and node.name!="Twigs":verify(not node.visible)
 hud.world.msaa_3d=Viewport.MSAA_2X
 for i in 20:await get_tree().process_frame
 menu.set_open(false)
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://textured-grass-24-106.png")
 menu.set_open(true)
 textured.item_selected.emit(2)
 for node in view.outdoor_view.get_node("Grass").get_children():
  if node is GeometryInstance3D and node.name!="Twigs":verify(node.visible)
 textured.item_selected.emit(0);verify(ground.get_shader_parameter("textured_grass")==false)
 hud.world.msaa_3d=Viewport.MSAA_8X
 var exp=app.find_child("VideoResolution",true,false).get_parent()
 var resolution=app.find_child("VideoResolution",true,false)
 var old_size=hud.world.size
 resolution.select(1);resolution.item_selected.emit(1);await get_tree().process_frame;await get_tree().process_frame
 verify(not hud.legacy_render_floor and hud.world.size.x<=old_size.x and hud.world.size.y<=old_size.y)
 resolution.select(0);resolution.item_selected.emit(0);await get_tree().process_frame;await get_tree().process_frame
 verify(hud.world.size==old_size)
 var quality=app.find_child("VideoFSRQuality",true,false)
 for i in range(1,5):
  quality.select(i);quality.item_selected.emit(i);await get_tree().process_frame
  verify(hud.world.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2)
  verify(is_equal_approx(hud.world.scaling_3d_scale,[1.,1.,1./1.5,1./1.7,.5][i]))
 quality.item_selected.emit(0);verify(hud.world.msaa_3d==Viewport.MSAA_8X and hud.world.scaling_3d_scale==1.)
 var vrs=app.find_child("VideoVRS",true,false)
 print("VRS hardware supported=",not vrs.disabled)
 if not vrs.disabled:
  for i in [1,2,0]:
   vrs.select(i);vrs.item_selected.emit(i);await get_tree().process_frame
   verify(hud.world.vrs_mode==(Viewport.VRS_DISABLED if i==0 else Viewport.VRS_TEXTURE))
 var lod=app.find_child("VideoTreeLOD",true,false)
 lod.select(1);lod.item_selected.emit(1)
 var originals:Dictionary={}
 for node in view.outdoor_view.get_node("Trees").find_children("*","MeshInstance3D",true,false):
  if node.has_meta("video_original_mesh"):
   originals[node]=node.get_meta("video_original_mesh")
   verify(node.mesh!=originals[node])
 verify(not originals.is_empty())
 lod.select(2);lod.item_selected.emit(2);await get_tree().process_frame
 lod.select(0);lod.item_selected.emit(0)
 for node in originals:verify(node.mesh==originals[node])
 print("VIDEO_EXPERIMENTS_CHECK resolution restore, FSR 100/67/59/50, VRS toggles, tree LOD restore meshes=",originals.size())
 key(hud);verify(not menu.visible and view.is_processing_unhandled_input())
 key(hud);verify(menu.visible and menu.home.visible)
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://escape-menu-24-103.png")
 menu.home.get_child(0).pressed.emit();await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://video-menu-24-105.png")
 menu.video.get_child(0).current_tab=1;await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://video-experiments-24-105.png")
 menu.video.get_child(menu.video.get_child_count()-1).pressed.emit()
 menu.home.get_child(1).pressed.emit();await get_tree().process_frame
 verify(is_instance_valid(app.play_button) and app.play_button.is_visible_in_tree())
 if failures>0:
  print("VIDEO_MENU_FAILED count=",failures);get_tree().quit(1);return
 print("VIDEO_MENU_PASS escape open/close, input restoration, AA off/2/4/8, shadow toggle and lighting refresh, detail choices, grass, back, main menu")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
