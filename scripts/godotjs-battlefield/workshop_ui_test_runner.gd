extends Node
func _ready():
 var editor:=preload("res://workshop_layout.gd").new()
 add_child(editor)
 while editor.client.busy:await get_tree().process_frame
 if editor.list.item_count<=0:fail(editor.status.text);return
 editor.client.library=ProjectSettings.globalize_path("user://workshop-ui-test-"+str(Time.get_ticks_usec()))
 for i in editor.list.item_count:
  if editor.list.get_item_metadata(i)=="wood-elf-archer":editor.list.select(i)
 await editor.open_selected()
 if editor.document.is_empty():fail(editor.status.text);return
 if not is_instance_valid(editor.actor):fail(editor.status.text);return
 var original:String=editor.document.name
 editor.document.name=original+" UI test";editor.document.modelAppearance={"hue":30.0,"contrast":0.9,"brightness":0.85};editor.document.equipment.primaryHandPose={"wrist":[3,0,0],"curl":[10,10,10,10,5],"axis":"z","opposition":0};editor.dirty=true
 await editor.perform("save")
 if editor.dirty:fail(editor.status.text);return
 await editor.open_selected()
 if editor.document.name!=original+" UI test":fail("Save/reopen mismatch");return
 var toned:=0
 for mesh in editor.actor.model.find_children("*","MeshInstance3D",true,false):
  for surface in mesh.mesh.get_surface_count():
   var material=mesh.get_active_material(surface)
   if material is ShaderMaterial and material.has_meta("workshop_cutoff"):toned+=1
 if toned==0:fail("Body appearance missing");return
 for mount in editor.actor.equipment.values():
  for mesh in mount.root.find_children("*","MeshInstance3D",true,false):
   for surface in mesh.mesh.get_surface_count():
    if mesh.get_active_material(surface) is ShaderMaterial and mesh.get_active_material(surface).get_shader_parameter("tone")!=Vector3(0,1,1):fail("Body tone leaked to equipment");return
 editor.play_action("move");editor.scrub(0.15)
 if editor.actor.clock!=0.15:fail("Scrub mismatch");return
 await editor.perform("activate")
 if not FileAccess.file_exists(editor.client.library.path_join(editor.mob_id).path_join("active.json")):fail(editor.status.text);return
 if not editor.actor.definition.has("asset_root"):fail("Missing generation");return
 var definition:Dictionary=editor.actor.definition.duplicate(true)
 while editor.hand_client.busy or editor.quiver_client.busy or editor.client.busy or editor.model_gallery.rendering:await get_tree().process_frame
 editor.free()
 var app=preload("res://app.tscn").instantiate();add_child(app)
 app.catalog[definition.id]=definition
 app.draft.map_id="validation-field"
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var found:=false
 for actor in app.preview.views.values():
  if actor.definition.id==definition.id:
   found=true
   if actor.definition.get("asset_root","")!=definition.asset_root:fail("Battlefield loaded old asset");return
 if not found:fail("Edited unit absent from battlefield");return
 app.show_title();await get_tree().process_frame;await get_tree().process_frame
 app.show_workshop()
 var reopened=app.screen.get_child(0)
 while reopened.client.busy:await get_tree().process_frame
 if reopened.list.item_count<=0:fail("Workshop reopen failed");return
 while reopened.model_gallery.rendering:await get_tree().process_frame
 app.show_title();await get_tree().process_frame;await get_tree().process_frame
 app.free()
 print("PASS native Workshop UI: open, edit, save, reopen, preview, scrub, activate, real battlefield, scene transitions, teardown")
 get_tree().quit()

func fail(reason:String):
 push_error("WORKSHOP_UI_FAIL: "+reason)
 get_tree().quit(1)
