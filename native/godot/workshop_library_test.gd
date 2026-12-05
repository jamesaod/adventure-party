extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=preload("res://workshop_layout.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 if editor.animation_library.kevin.is_empty() or editor.animation_library.shared.is_empty():fail("Catalogs unavailable");return
 editor.client.library=ProjectSettings.globalize_path("user://workshop-library-test-"+str(Time.get_ticks_usec()))
 var result:Dictionary=await editor.service_request({"op":"open","id":"wood-elf-archer"});editor.accept(result)
 # A fresh authoring scenario in this isolated test library, not an already-filled MOB.
 editor.document.clips=[];editor.document.assignments={};editor.rebuild_tabs()
 var assignments:String=JSON.stringify(editor.document.assignments)
 for source in ["shared","kevin"]:
  editor.animation_filters.source=source;editor.animation_filters.category="";editor.clip_search="";editor.filter_clips()
  var chosen:Dictionary={}
  for clip in editor.visible_clips:
   if clip.has("libraryKey"):chosen=clip;break
  if chosen.is_empty():fail("Missing lazy library entry: "+source);return
  var count:int=editor.document.clips.size()
  await editor.browse_animation(chosen.id)
  if editor.loading_animation or editor.document.clips.size()<=count:fail("Lazy selection failed: "+editor.status.text);return
  if not is_instance_valid(editor.actor):fail("Imported animation did not build native preview");return
  var index:int=editor.clip_picker.selected
  if editor.document.clips[index].id!=editor.selected_clip_id:fail("Imported clip not selected");return
  if not editor.actor.definition.assignments.has("clip__"+str(index)):fail("Imported source clip missing from preview");return
  if JSON.stringify(editor.document.assignments)!=assignments:fail("Import altered action assignments");return
  count=editor.document.clips.size();await editor.browse_animation(editor.selected_clip_id)
  if editor.document.clips.size()!=count:fail("Repeated selection duplicated imported animation");return
  print("PASS lazy ",source," selection, import, native preview, repeat selection and assignment preservation")
 editor.show_stage(1);await process_frame
 var initial_fit:Dictionary=editor.fits.main.duplicate(true)
 var expected_origin:Vector3=editor.actor.equipment.main.fit.origin
 editor.fit_slot="main";editor.nudge_fit(0,0.005,false)
 if absf(editor.actor.equipment.main.fit.origin.x-expected_origin.x-0.005)>0.00001:fail("Numeric fitting changed the catalog origin incorrectly");return
 editor.fits.main=initial_fit;editor.apply_live_fit()
 editor.fit_space="world";editor.update_fit_axes()
 if not editor.fit_axes.global_basis.orthonormalized().is_equal_approx(Basis.IDENTITY):fail("World fitting axes rotate with the model");return
 editor.fit_enabled=false;editor.update_fit_axes()
 if editor.fit_axes.visible:fail("Disabled fitting handles remain visible");return
 editor.fit_enabled=true
 editor.playing=false
 await process_frame
 while editor.hand_client.busy:await process_frame
 var baseline:Dictionary=editor.document.equipment.get("primaryHandPose",{}).duplicate(true)
 editor.document.equipment.primaryHandPose={"wrist":[20,10,0],"curl":[30,40,50,60,20],"axis":"z","opposition":10}
 await process_frame
 while editor.hand_client.busy:await process_frame
 await process_frame
 if editor.hand_deltas.is_empty():fail("Live hand pose produced no corrections");return
 var bone:int=editor.hand_deltas[0].index
 var rotation:Quaternion=editor.actor.skeleton.get_bone_pose_rotation(bone)
 for i in 20:await process_frame
 if rotation.angle_to(editor.actor.skeleton.get_bone_pose_rotation(bone))>0.001:fail("Live hand adjustments accumulated across frames");return
 editor.document.equipment.primaryHandPose=baseline
 await process_frame
 while editor.hand_client.busy:await process_frame
 await process_frame
 if not editor.hand_deltas.is_empty():fail("Reset hand pose did not restore compiled pose");return
 var equipment_materials:Array=[]
 for mount in editor.actor.equipment.values():
  for mesh in mount.root.find_children("*","MeshInstance3D",true,false):
   if mesh.mesh!=null:
    for surface in mesh.mesh.get_surface_count():equipment_materials.append([mesh,surface,mesh.get_active_material(surface)])
 editor.document.modelAppearance={"hue":20,"contrast":1.2,"brightness":0.8}
 await process_frame
 for record in equipment_materials:
  if record[0].get_active_material(record[1])!=record[2]:fail("Body appearance altered equipment materials");return
 editor.document.modelAppearance={"hue":0,"contrast":1,"brightness":1}
 await process_frame
 for mesh in editor.actor.model.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh!=null:
   for surface in mesh.mesh.get_surface_count():
    var material=mesh.get_active_material(surface)
    if material is ShaderMaterial and material.has_meta("workshop_source") and not material.get_meta("workshop_noon",false):fail("Neutral appearance failed to restore material");return
    if material is ShaderMaterial and material.get_meta("workshop_noon",false) and material.get_shader_parameter("tone")!=Vector3(0,1,1):fail("Neutral appearance retained a tone offset");return
 print("PASS live hand correction, non-compounding playback, reset and appearance equipment isolation")
 editor.free();await process_frame;quit()
func fail(reason:String):push_error(reason);quit(1)
