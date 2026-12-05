extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_INVENTORY_FAIL "+message)
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ready():call_deferred("run")
func run():
 var timer:=Timer.new();timer.wait_time=300;timer.one_shot=true;add_child(timer);timer.timeout.connect(func():push_error("GRAPH_INVENTORY_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timer.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-inventory-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json"
 for mob in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(mob)
  var original:Dictionary=e.document.duplicate(true);var fits:Dictionary=e.fits.duplicate(true);var actor_id:int=e.actor.get_instance_id();var inv=e.inventory_tools
  e.select_node("group_5");e.reveal(["inventoryItems"]);e.reveal(["weaponLoadouts"])
  check(same(e.document,original),"view preserves all saved fields "+mob)
  e.epoch+=1;e.edit_value(["inventoryItems"],[{"id":"dagger","quantity":2,"location":"main-hand","extension":"retained"},{"id":"shield-orc","quantity":1,"location":"off-hand"}])
  inv.add_item(["inventoryItems"],"dagger",3,false)
  check(e.document.inventoryItems.size()==2 and e.document.inventoryItems[0].quantity==5 and e.document.inventoryItems[0].location=="main-hand" and e.document.inventoryItems[0].extension=="retained","original add merge preserves location and extensions")
  e.undo_edit(false);check(e.document.inventoryItems[0].quantity==2,"merge undo")
  inv.add_item(["inventoryItems"],"dagger",9999,false);check(e.document.inventoryItems[0].quantity==2,"overflow rejected")
  inv.add_item(["inventoryItems"],"longbow",1,false)
  check(not inv.set_location(["inventoryItems",2],"main-hand"),"two-handed conflict rejected")
  check(e.document.inventoryItems[2].location=="back","rejected location unchanged")
  inv.set_location(["inventoryItems",0],"back");inv.set_location(["inventoryItems",1],"inventory")
  check(inv.set_location(["inventoryItems",2],"main-hand"),"two-handed assignment after freeing both hands")
  check(not inv.set_location(["inventoryItems",1],"off-hand"),"two-handed weapon occupies both hands")
  e.epoch+=1;e.edit_value(["weaponLoadouts"],{"enabled":true,"options":[{"label":"Reserve","weight":100,"items":[{"id":"dagger","quantity":1,"location":"back"}]}]})
  inv.show({"path":["weaponLoadouts","options",0]})
  var before:Dictionary=e.document.duplicate(true);var start:=Time.get_ticks_usec();inv.roll_sample()
  print("GRAPH_INVENTORY_SAMPLE_US ",Time.get_ticks_usec()-start)
  check(same(before,e.document) and e.actor.get_instance_id()==actor_id,"sample is non-mutating and keeps preview")
  inv.show({"path":["weaponLoadouts"]});var stored_options:Array=e.document.weaponLoadouts.options.duplicate(true)
  e.controls.loadouts_enabled.button_pressed=false
  check(same(stored_options,e.document.weaponLoadouts.options),"disabled table retains authored options")
  var fixed_sample:Dictionary=inv.query({"op":"loadout-sample","draft":e.document})
  check(same(fixed_sample.sample.inventory,e.document.inventoryItems),"disabled table uses fixed inventory")
  e.controls.loadouts_enabled.button_pressed=true;inv.show({"path":["weaponLoadouts","options",0]})
  e.controls["Chance (%)"].value=70
  check(inv.feedback.text.contains("70.0%") and inv.feedback.text.contains("total 100"),"incomplete probability feedback")
  inv.roll_sample();check(e.status.text.contains("total 100"),"incomplete sample rejected")
  e.controls["Chance (%)"].value=100
  inv.add_loadout();check(e.document.weaponLoadouts.options.size()==2,"add loadout")
  inv.add_item(["weaponLoadouts","options",1,"items"],"shield-orc",1,true)
  check(e.document.weaponLoadouts.options[1].items.size()==1,"add optional item")
  inv.set_location(["weaponLoadouts","options",1,"items",0],"off-hand")
  check(inv.feedback.text.contains("Multiple items"),"original combined hand validation")
  e.confirm_delete(["weaponLoadouts","options",1])
  for child in e.get_children():
   if child is ConfirmationDialog:child.confirmed.emit();break
  check(e.document.weaponLoadouts.options.size()==1,"confirmed loadout removal")
  e.undo_edit(false);check(e.document.weaponLoadouts.options.size()==2,"loadout removal undo")
  # Return to the authored fixture, then make a deliberately small persistent edit.
  e.document=original.duplicate(true);e.fits=fits.duplicate(true);e.undo_stack=[];e.redo_stack=[];e.dirty=false
  inv.show({"path":["inventoryItems"]})
  inv.add_item(["inventoryItems"],"dagger",1,false)
  inv.show({"path":["inventoryItems"]});e.controls.inventory_notes.text=original.equipment.get("inventory","")+"\nGraph inventory QA"
  e.epoch+=1;e.edit_value(["weaponLoadouts"],{"enabled":true,"options":[{"label":"QA reserve","weight":100,"items":[{"id":"dagger","quantity":2,"location":"back"}]}]})
  var expected:Dictionary=e.document.duplicate(true)
  await e.save_project();check(not e.dirty,"save succeeds "+mob)
  await e.open_project(mob);check(same(expected,e.document),"full document save/reopen "+mob);check(same(fits,e.fits),"fitting preserved "+mob)
  var exported:Dictionary=await e.request({"op":"export","id":mob,"file":e.client.library+"-"+mob+".zip"})
  check(not exported.is_empty(),"ZIP export "+mob)
  var library:String=e.client.library;e.client.library=library+"-import"
  var imported:Dictionary=await e.request({"op":"import","id":mob,"file":library+"-"+mob+".zip"})
  check(imported.has("pack") and same(imported.pack.draft,expected),"ZIP preserves inventory and other settings "+mob);e.client.library=library
  e.select_node("group_5");e.fit_canvas();await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-inventory-"+mob+".png")
  print("GRAPH_INVENTORY_FIXTURE ",mob)
 print("GRAPH_INVENTORY_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()
