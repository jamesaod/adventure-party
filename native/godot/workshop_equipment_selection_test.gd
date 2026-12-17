extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=preload("res://workshop_layout.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 if not editor.client.use_temporary_library():return
 var result:Dictionary=await editor.service_request({"op":"open","id":"orc-warrior"})
 editor.accept(result);await editor.perform("preview");editor.show_stage(1)
 var original:Dictionary=editor.fits.main.duplicate(true)
 for pair in [["off","dagger"],["main","none"],["off","none"],["main","axe-1"]]:
  var pick:OptionButton=editor.controls[pair[0]]
  var index:int=-1
  for i in pick.item_count:
   if pick.get_item_metadata(i)==pair[1]:index=i
  if index<0:push_error("Missing equipment option");quit(1);return
  pick.select(index);pick.item_selected.emit(index)
  while editor.client.busy:await process_frame
  for i in 3:await process_frame
  if editor.document.equipment[pair[0]]!=pair[1] or editor.actor.equipment.has(pair[0])!=(pair[1]!="none"):
   push_error("Selector did not update attachment: "+str(pair));quit(1);return
 if JSON.stringify(editor.fits.main)!=JSON.stringify(original):push_error("Switching lost original saved fit");quit(1);return
 while editor.hand_client.busy or editor.client.busy:await process_frame
 var workspace:String=editor.client.library.get_base_dir()
 if not DirAccess.dir_exists_absolute(workspace):push_error("Missing temporary workspace");quit(1);return
 editor.free();await process_frame
 if DirAccess.dir_exists_absolute(workspace):push_error("Test library survived editor teardown");quit(1);return
 print("PASS equipment selector signals: independent weapons, remove each hand, restore original fit and immediate preview")
 quit()


