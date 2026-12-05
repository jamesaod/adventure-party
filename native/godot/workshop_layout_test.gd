extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=preload("res://workshop_layout.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 if editor.list.item_count==0:fail(editor.status.text);return
 editor.client.library=ProjectSettings.globalize_path("user://workshop-layout-test-"+str(Time.get_ticks_usec()))
 var result:Dictionary=await editor.service_request({"op":"open","id":"wood-elf-archer"})
 if result.is_empty():fail(editor.status.text);return
 editor.accept(result)
 while editor.model_gallery.rendering or not editor.model_gallery.pending.is_empty():await process_frame
 if editor.model_gallery.cards.size()!=editor.catalogs.models.size():fail("Gallery omitted original catalog entries");return
 for card in editor.model_gallery.cards.values():
  if card.picture.texture==null:fail("Source-pose thumbnail failed: "+card.button.tooltip_text);return
  var picture:Image=card.picture.texture.get_image();var background:Color=picture.get_pixel(0,0);var visible_pixels:=0
  for y in range(0,picture.get_height(),4):
   for x in range(0,picture.get_width(),4):
    var pixel:Color=picture.get_pixel(x,y)
    if absf(pixel.r-background.r)+absf(pixel.g-background.g)+absf(pixel.b-background.b)>0.1:visible_pixels+=1
  if visible_pixels<30:fail("Thumbnail contains only background: "+card.button.tooltip_text);return
 var before_selection:=JSON.stringify(editor.document)
 var first_id:String=editor.catalogs.models[0].id
 editor.model_gallery.select(first_id)
 if editor.selected_model!=first_id or JSON.stringify(editor.document)!=before_selection or editor.dirty:fail("Gallery selection changed the current draft");return
 var gallery_key:=InputEventKey.new();gallery_key.pressed=true;gallery_key.keycode=KEY_END
 editor.model_gallery.navigate(first_id,gallery_key)
 var last_id:String=editor.catalogs.models[-1].id
 if not editor.model_gallery.cards[last_id].button.has_focus():fail("Gallery End key did not focus last card");return
 root.size=Vector2i(1280,900)
 await process_frame;await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://workshop-layout-model.png")
 var original:Dictionary=editor.document.duplicate(true)
 var world_id:int=editor.world.get_instance_id()
 for step in 6:
  editor.show_stage(step);await process_frame
  if editor.world.get_instance_id()!=world_id:fail("Stage change replaced preview world");return
  if editor.center_panel.visible!=(step not in [3,4]):fail("Original preview visibility differs");return
  if editor.gallery.visible!=(step==0):fail("Gallery belongs only to Model stage");return
  var ids:Array=[]
  match step:
   0:ids=["raceId","gender","morale"]
   1:ids=["main","off","shield","back","gripSlot","handAxis"]
   2:ids=["templateType","species","ac","thaco","notes","behavior.target"]
   3:ids=["inventoryItem","inventoryCount","weaponLoadoutsEnabled"]
   4:ids=["abilities","combat.magicResistance","behavior.spellRole"]
  for id in ids:
   if not editor.controls.has(id):fail("Missing original control "+id);return
  if step==2 and not editor.right_panel.is_ancestor_of(editor.controls.notes):fail("Design notes moved from right");return
  if step==4 and not editor.right_panel.is_ancestor_of(editor.controls["combat.magicResistance"]):fail("Magic defenses misplaced");return
 if editor.dirty:fail("Viewing stages changed draft dirty state");return
 editor.show_stage(0);await process_frame;await process_frame
 editor.page_scroll.scroll_vertical=int(editor.page_scroll.get_v_scroll_bar().max_value)
 await process_frame;await process_frame
 var footer_rect:Rect2=editor.next_button.get_global_rect()
 if not editor.page_scroll.get_global_rect().encloses(footer_rect):fail("Page scrolling cannot reach footer");return
 editor.clip_picker.select(0);editor.select_clip(0)
 var selected_before:String=editor.selected_clip_id
 editor.clip_search="__no_such_animation__";editor.filter_clips()
 if not editor.visible_clips.is_empty() or not editor.filtered_picker.disabled or editor.selected_clip_id!=selected_before:fail("Empty filter lost selection or left selector enabled");return
 editor.clip_search="";editor.animation_filters.source="loaded";editor.animation_filters.sort="duration";editor.filter_clips()
 for i in editor.filtered_picker.item_count:
  if editor.filtered_picker.get_item_metadata(i)!=editor.visible_clips[i].id:fail("Filtered selector maps to wrong source clip");return
 editor.filtered_picker.select(editor.filtered_picker.item_count-1);editor.filtered_picker.item_selected.emit(editor.filtered_picker.item_count-1)
 if editor.selected_clip_id!=editor.visible_clips[-1].id:fail("Sorted selector selected the wrong source clip");return
 if editor.dirty:fail("Browsing animations marked the draft dirty");return
 editor.page_scroll.scroll_vertical=0
 editor.show_stage(2);editor.controls.thaco.value=17
 if editor.document.stats.thaco!=17 or not editor.dirty:fail("Statistics binding failed");return
 editor.show_stage(0);editor.controls.gender.select(2);editor.controls.gender.item_selected.emit(2)
 if editor.document.gender!="female":fail("Identity binding failed");return
 await editor.perform("save")
 if editor.dirty:fail(editor.status.text);return
 if JSON.stringify(editor.document.assignments)!=JSON.stringify(original.assignments) or JSON.stringify(editor.document.inventoryItems)!=JSON.stringify(original.inventoryItems):
  print("BEFORE ",JSON.stringify(original.assignments)," INVENTORY ",JSON.stringify(original.inventoryItems))
  print("AFTER ",JSON.stringify(editor.document.assignments)," INVENTORY ",JSON.stringify(editor.document.inventoryItems))
  fail("Layout edits changed unrelated authored data");return
 editor.show_stage(0);editor.clip_picker.select(0);editor.select_clip(0)
 var clip_id:String=editor.document.clips[0].id
 editor.range_fields.start=0.01;editor.range_fields.end=minf(0.5,editor.document.clips[0].duration);editor.range_fields.speed=0.8
 editor.assign_selected("one-handed-swing")
 var assigned:Dictionary=editor.document.assignments["one-handed-swing"][0]
 if assigned.clipId!=clip_id or assigned.start!=0.01 or assigned.speed!=0.8:fail("Assign selected replaced selected clip/range with previous assignment");return
 editor.animated_idle=false;editor.assign_selected("idle")
 var idle:Dictionary=editor.document.assignments.idle[0]
 if idle.mode!="pose" or idle.start!=idle.end or idle.loop:fail("Frozen idle semantics differ from original");return
 editor.animated_idle=true
 var payload:Dictionary={"type":"application/x-workshop-clip","clipId":clip_id}
 var slot=editor.assignment_slots["one-handed-swing"]
 if slot._can_drop_data(Vector2.ZERO,{"type":"other","clipId":clip_id}) or slot._can_drop_data(Vector2.ZERO,{"type":"application/x-workshop-clip","clipId":"missing"}):fail("Drop target accepted invalid source");return
 if not slot._can_drop_data(Vector2.ZERO,payload):fail("Drop target rejected loaded clip");return
 editor.range_fields.start=0.02;editor.range_fields.end=minf(0.4,editor.document.clips[0].duration);editor.range_fields.speed=0.7
 slot._drop_data(Vector2.ZERO,payload)
 assigned=editor.document.assignments["one-handed-swing"][0]
 if assigned.start!=0.02 or assigned.speed!=0.7:fail("Drop discarded current clip trims");return
 var deaths:int=editor.document.assignments.get("death",[]).size()
 editor.assignment_slots.death._drop_data(Vector2.ZERO,payload)
 if editor.document.assignments.death.size()!=deaths+1 or editor.document.assignments.death[-1].loop:fail("Death drop did not append a non-looping variation");return
 var second_id:String=editor.document.clips[1].id
 editor.assignment_slots.move._drop_data(Vector2.ZERO,{"type":"application/x-workshop-clip","clipId":second_id})
 if editor.document.assignments.move[0].clipId!=second_id:fail("Dropping another clip assigned previous selection");return
 editor.show_stage(4)
 editor.assignment_slots.cast._drop_data(Vector2.ZERO,payload)
 if editor.document.assignments.cast[0].clipId!=clip_id:fail("Casting slot drop failed");return
 var two_handed:String="";var one_handed:String=""
 for entry in editor.catalogs.items:
  if entry.handsRequired==2:two_handed=entry.id
  elif entry.category=="weapon":one_handed=entry.id
 if two_handed.is_empty() or one_handed.is_empty():fail("Missing inventory test weapons");return
 editor.document.inventoryItems=[{"id":two_handed,"quantity":1,"location":"main-hand"},{"id":one_handed,"quantity":1,"location":"back"}]
 editor.show_stage(3);editor.dirty=false
 var location=editor.controls.location1;location.select(0);location.item_selected.emit(0)
 if editor.document.inventoryItems[1].location!="back" or editor.dirty or location.get_item_metadata(location.selected)!="back":fail("Two-handed conflict was not rejected without mutation");return
 location=editor.controls.location0;location.select(2);location.item_selected.emit(2)
 location=editor.controls.location1;location.select(0);location.item_selected.emit(0)
 if editor.document.inventoryItems[1].location!="off-hand":fail("Free hand rejected an item");return
 editor.dirty=false;location=editor.controls.location0;location.select(1);location.item_selected.emit(1)
 if editor.document.inventoryItems[0].location!="back" or editor.dirty:fail("Two-handed item bypassed occupied off-hand");return
 editor.show_stage(2)
 editor.controls["hpMode-roll"].button_pressed=true
 editor.controls.hpDiceCount.value=3;editor.controls.hpDiceSides.value=6;editor.controls.hpDiceModifier.value=-2
 if editor.document.creature.combat.hitDice!="3d6-2":fail("HP dice inputs did not preserve original formula");return
 if editor.controls.hp.editable or not editor.controls.hpDiceCount.editable:fail("Inactive HP mode fields remained editable");return
 var identity:int=editor.controls.hpDiceCount.get_instance_id()
 editor._process(0.3)
 if editor.controls.hpDiceCount.get_instance_id()!=identity or editor.report_label.text.find("THAC0:")==-1:fail("Live report rebuilt controls or omitted original calculation");return
 editor.controls["hpMode-range"].button_pressed=true
 editor.controls.hpRangeMin.value=4;editor.controls.hpRangeMax.value=12;editor.controls.hpRangeModifier.value=2
 if editor.document.creature.combat.hpRangeMax!=12 or editor.controls.hpDiceCount.editable:fail("HP range mode failed");return
 for width in [900,600,1280]:
  root.size=Vector2i(width,900);await process_frame;await process_frame
  editor.update_responsive()
  if editor.columns.vertical!=(width<=650):fail("Small-window column flow failed");return
  var right_parent=editor.right_panel.get_parent().get_parent().get_parent()
  if (right_parent==editor.column_stack)!=(width>650 and width<=1100):fail("Medium-window right panel flow failed: "+str(width)+" / "+str(editor.responsive_mode)+" / "+str(root.get_visible_rect().size));return
 var selected_id:String=editor.model_gallery.cards.keys()[0]
 editor.model_gallery.select(selected_id)
 if not editor.gallery_selection.text.begins_with(editor.model_gallery.cards[selected_id].label):fail("Model selection lost its label after tooltip removal");return
 for card in editor.model_gallery.cards.values():
  if not card.button.tooltip_text.is_empty():fail("Gallery hover help remains");return
 for button in editor.stage_buttons:
  if not button.tooltip_text.is_empty():fail("Stage hover help remains");return
 editor.free();await process_frame
 print("PASS original Workshop stage layout, placement, preview lifetime, field bindings, save preservation")
 quit()
func fail(reason:String):push_error("WORKSHOP_LAYOUT_FAIL: "+reason);quit(1)
