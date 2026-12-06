extends Node
# All existing creature data stays at its original path; only presentation moves inline.
var editor:Control
var encounter_only:=false
var fields:Dictionary={}
var content:VBoxContainer
var node_size:=Vector2.ZERO
var scroll:ScrollContainer
var definitions:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://workshop_fields.json"))
func populate(card:GraphNode):
 var saved:Array=editor.positions.get(editor.mob_id,{}).get(str(card.name),[])
 if saved.size()>=4:node_size=Vector2(saved[2],saved[3])
 fields.clear()
 for child in card.get_children():card.remove_child(child);child.queue_free()
 card.custom_minimum_size.x=440
 card.resizable=true
 if not card.resize_request.is_connected(resize_card.bind(card)):card.resize_request.connect(resize_card.bind(card))
 var panel:=StyleBoxFlat.new();panel.bg_color=Color("10283f");panel.border_color=Color("796e52");panel.set_border_width_all(1);panel.set_corner_radius_all(4);panel.content_margin_left=10;panel.content_margin_right=10;panel.content_margin_top=6;panel.content_margin_bottom=8
 card.add_theme_stylebox_override("panel",panel);card.add_theme_stylebox_override("panel_selected",panel)
 scroll=ScrollContainer.new();scroll.custom_minimum_size=Vector2(420,440);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;card.add_child(scroll)
 if node_size!=Vector2.ZERO:card.set_deferred("size",node_size)
 content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(content)
 var creature:Dictionary=editor.document.get("creature",{})
 var sections:Array=["encounter"] if encounter_only else ["behavior","identity"]
 for section in sections:
  if creature.has(section):section_fields(section,creature[section])
 for section in creature:
  if not encounter_only and section not in ["version","behavior","identity","body","combat","attacks","traits","spells","encounter"]:section_fields(section,creature[section])
 card.set_slot(0,true,0,Color("d7b66b"),true,0,Color("72c9e8"));set_editable(not editor.client.busy)
func section_fields(section:String,value):
 var title:String={"behavior":"AI preferences","identity":"Creature identity","body":"Body & movement","combat":"Combat & defenses","attacks":"Natural attacks","traits":"Traits","spells":"Spells","encounter":"Encounter & lore"}.get(section,section.capitalize())
 if section!="identity":editor.label(content,title,15)
 if section=="behavior" and value is Dictionary:
  var ordered:Array=["target","style","memory","hazard","retreat","avoidOpportunity"]
  for key in value:
   if not ordered.has(key):ordered.append(key)
  for key in ordered:
   if value.has(key):draw_value(["creature",section,key],value[key])
 else:draw_value(["creature",section],value)
func draw_value(path:Array,value):
 if value is Dictionary:
  for key in value:draw_value(path+[key],value[key])
 elif value is Array:
  for i in value.size():
   editor.label(content,"Entry "+str(i+1),14);draw_value(path+[i],value[i])
   editor.button(content,"Remove entry…",func():confirm_remove(path,i))
  if value.is_empty():editor.label(content,"None",13)
  if path[-1] in ["attacks","traits","spells"]:editor.button(content,"Add "+str(path[-1]).trim_suffix("s"),func():add_entry(path))
 else:field(path,value)
func field(path:Array,value):
 if path.size()==3 and path[1]=="identity" and path[2] in ["subtype","description","languages"]:return
 var title:=str(path[-1]).capitalize();var options:Array=editor.options_for(path)
 for group in definitions.values():
  for spec in group:
   if path.size()==3 and spec[0]==str(path[1])+"."+str(path[2]):title=spec[1].split(" (")[0]
 if path==["creature","identity","alignment"]:options=["lawful good","neutral good","chaotic good","lawful neutral","true neutral","chaotic neutral","lawful evil","neutral evil","chaotic evil"]
 if path==["creature","combat","hpMode"]:options=["fixed","roll","range"]
 var line:=HBoxContainer.new();content.add_child(line)
 var label:=Label.new();label.text=title+":";label.custom_minimum_size.x=200;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;line.add_child(label)
 var c:Control
 if not options.is_empty():
  var pick:=OptionButton.new();pick.fit_to_longest_item=false;c=pick;var found:=false
  for option in options:
   var v=option[0] if option is Array else option;var caption=option[1] if option is Array else option
   pick.add_item(str(caption));pick.set_item_metadata(pick.item_count-1,v)
   if v==value:pick.select(pick.item_count-1);found=true
  if not found:pick.add_item(str(value));pick.set_item_metadata(pick.item_count-1,value);pick.select(pick.item_count-1)
  pick.item_selected.connect(func(i):editor.epoch+=1;edit(path,pick.get_item_metadata(i)))
 elif value is bool:
  var check:=CheckBox.new();c=check;check.button_pressed=value;check.toggled.connect(func(v):editor.epoch+=1;edit(path,v))
 elif value is float or value is int:
  var spin:=SpinBox.new();c=spin;spin.min_value=-1000000;spin.max_value=1000000000;spin.step=1;spin.value=value;spin.value_changed.connect(func(v):edit(path,v))
 else:
  var text:=LineEdit.new();c=text;text.text="" if value==null else str(value);text.placeholder_text="Inherited" if value==null else ""
  text.text_changed.connect(func(v):
   if path[-1]=="naturalArmorClass":
    if v.is_empty() or v.is_valid_int():edit(path,null if v.is_empty() else int(v))
   else:edit(path,v))
 c.custom_minimum_size.x=185;c.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(c);fields[JSON.stringify(path)]=c
 if path.size()==3 and path[1]=="combat" and (str(path[2]).begins_with("save") or path[2]=="magicResistance"):editor.rules_tools.attach(line,path[2])
 c.focus_entered.connect(func():editor.epoch+=1)
func edit(path:Array,value):
 editor.edit_value(path,value);editor.refresh_timer.stop();editor.rules_tools.refresh()
 if path==["creature","combat","hitDice"]:editor.characteristics_tools.update_hp_summary()
func add_entry(path:Array):
 if editor.client.busy:return
 var rows:Array=editor.value_at(path).duplicate(true)
 var entry:Dictionary
 match path[-1]:
  "attacks":entry={"name":"Claw","count":1,"damageSM":"1d4","damageL":"1d4","type":"S","target":"same","animation":"claw"}
  "traits":entry={"kind":"custom","name":"New trait","amount":0,"delay":0,"exceptions":"","description":""}
  "spells":entry={"id":editor.catalogs.spells[0].id,"kind":"learned","level":1,"uses":1,"notes":""}
 rows.append(entry);editor.epoch+=1;edit(path,rows);refresh()
func confirm_remove(path:Array,index:int):
 if editor.client.busy:return
 var dialog:=ConfirmationDialog.new();dialog.dialog_text="Remove this entry?";add_child(dialog)
 dialog.confirmed.connect(func():var rows:Array=editor.value_at(path).duplicate(true);rows.remove_at(index);editor.epoch+=1;edit(path,rows);refresh();dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()
func refresh():
 var offset:=scroll.scroll_vertical;populate(editor.graph.get_node("encounter_data" if encounter_only else "group_6"));scroll.set_deferred("scroll_vertical",offset)
func set_editable(enabled:bool):
 for c in fields.values():
  if not is_instance_valid(c):continue
  if c is BaseButton:c.disabled=not enabled
  elif c is LineEdit or c is SpinBox:c.editable=enabled

func resize_card(requested:Vector2,card:GraphNode):
 card.size=requested.max(card.get_combined_minimum_size())
 node_size=card.size
