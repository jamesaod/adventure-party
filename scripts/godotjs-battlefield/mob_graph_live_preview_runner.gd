extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_LIVE_PREVIEW_FAIL "+message)
func _ready():call_deferred("run")
func run():
 var timer:=Timer.new();timer.wait_time=240;timer.one_shot=true;add_child(timer);timer.timeout.connect(func():push_error("GRAPH_LIVE_PREVIEW_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timer.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-live-preview-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json"
 for mob in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(mob)
  var original:Dictionary=e.document.duplicate(true);var actor_id:int=e.actor.get_instance_id();var builds:int=e.live_preview.full_builds;var base:float=e.document.height;var camera_size:float=e.camera.size
  check(e.live_preview.materials.size()>0,"body materials available")
  var shader_id:int=e.live_preview.materials[0].shader.get_instance_id()
  var start:=Time.get_ticks_usec()
  for i in 100:
   e.identity_tools.fields.brightness.value=80+i%40
   e.identity_tools.fields.hue.value=i-50
  var micros:int=Time.get_ticks_usec()-start
  check(e.live_preview.materials[0].get_shader_parameter("tone")==Vector3(deg_to_rad(49),1,.99),"live shader uniforms")
  check(e.live_preview.materials[0].shader.get_instance_id()==shader_id,"no shader rebuild for tone")
  e.identity_tools.fields.feet.value=5;e.identity_tools.fields.inches.value=5
  check(is_equal_approx(e.actor.scale.y,e.document.height/base),"live height scale")
  check(e.camera.size==camera_size,"height change stays visible against fixed camera")
  await get_tree().create_timer(.5).timeout
  check(e.actor.get_instance_id()==actor_id and e.live_preview.full_builds==builds and not e.client.busy,"edits retain loaded actor without RPC conversion")
  e.undo_edit(false);check(is_equal_approx(e.actor.scale.y,e.document.height/base),"height undo updates preview")
  e.undo_edit(true);check(is_equal_approx(e.actor.scale.y,e.document.height/base),"height redo updates preview")
  e.find_node(e.document.name);await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-live-preview-"+mob+".png")
  check(e.height_ruler.clip_contents,"ruler stays inside preview")
  var scale_before:Vector3=e.actor.scale
  e.camera_zoom*=2;e.update_camera();await RenderingServer.frame_post_draw
  check(e.actor.scale==scale_before,"zoom does not change authored height")
  get_viewport().get_texture().get_image().save_png("user://graph-live-preview-zoom-"+mob+".png")
  e.camera_zoom/=2;e.update_camera()
  print("GRAPH_LIVE_PREVIEW_EDIT_US ",mob," edits=200 total=",micros," last=",e.live_preview.last_live_us)
  await e.save_project();await e.open_project(mob)
  check(is_equal_approx(e.actor.scale.y,1),"reopened actor uses saved physical height once")
  check(e.live_preview.materials[0].get_shader_parameter("tone")==Vector3(deg_to_rad(49),1,.99),"saved appearance restored")
  # Axis requires conversion; changing it automatically schedules one rebuild.
  e.identity_tools.edit("modelUpAxis","Z")
  await get_tree().create_timer(.3).timeout
  while e.client.busy:await get_tree().process_frame
  await get_tree().process_frame
  check(e.live_preview.baseline_axis=="Z","up-axis auto rebuild")
  e.identity_tools.edit("modelUpAxis","Y")
  await get_tree().create_timer(.3).timeout
  while e.client.busy:await get_tree().process_frame
  await get_tree().process_frame
  check(e.live_preview.baseline_axis=="Y","axis restores without manual update")
  e.dirty=false
 print("GRAPH_LIVE_PREVIEW_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()
