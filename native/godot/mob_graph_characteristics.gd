extends Node
# Inline statistics and authored class rows. Values stay in the original draft paths.
var editor:Control
var node_size:=Vector2.ZERO
var fields:Dictionary={}
var classes_box:VBoxContainer
var class_choice:OptionButton
const NUMBERS=[["hp","HP",1,1000000],["ac","AC",-100,100],["thaco","THAC0",-100,100],["move","Move",0,1000],["morale","Morale",2,20],["xp","XP",0,1000000000],["str","Strength",3,25],["dex","Dexterity",3,25],["con","Constitution",3,25],["int","Intelligence",3,25],["wis","Wisdom",3,25],["cha","Charisma",3,25]]
func populate(card:GraphNode):
 var saved:Array=editor.positions.get(editor.mob_id,{}).get(str(card.name),[])
 if saved.size()>=4:node_size=Vector2(saved[2],saved[3])
 fields.clear()
 for child in card.get_children():card.remove_child(child);child.queue_free()
 card.custom_minimum_size.x=440
 var panel:=StyleBoxFlat.new();panel.bg_color=Color("10283f");panel.border_color=Color("796e52");panel.set_border_width_all(1);panel.set_corner_radius_all(4);panel.content_margin_left=10;panel.content_margin_right=10;panel.content_margin_top=6;panel.content_margin_bottom=8
 card.add_theme_stylebox_override("panel",panel);card.add_theme_stylebox_override("panel_selected",panel)
 card.resizable=true
 if not card.resize_request.is_connected(resize_card.bind(card)):card.resize_request.connect(resize_card.bind(card))
 var scroll:=ScrollContainer.new();scroll.custom_minimum_size=Vector2(420,440);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;card.add_child(scroll)
 var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",4);scroll.add_child(body)
 if node_size!=Vector2.ZERO:card.set_deferred("size",node_size)
 var character:bool=editor.document.get("templateType","mob")=="character"
 card.title="Characteristics & classes" if character else "Characteristics"
 editor.combat_fields.fields.clear();editor.combat_fields.content=body
 if not character:
  editor.combat_fields.field(["creature","combat","hitDice"],editor.document.creature.combat.hitDice)
  var summary:=Label.new();body.add_child(summary);fields.hp_summary=summary;update_hp_summary()
 editor.rules_tools.setup(body)
 var numbers:=GridContainer.new();numbers.columns=3;numbers.add_theme_constant_override("h_separation",8);numbers.add_theme_constant_override("v_separation",3);body.add_child(numbers)
 for item in NUMBERS:
  if item[0] in ["morale"] or (item[0]=="hp" and not character):continue
  var title:String="Maximum HP" if item[0]=="hp" else ("Earned XP" if character else "XP award") if item[0]=="xp" else item[1]
  caption(numbers,title);var spin:=SpinBox.new();spin.min_value=item[2];spin.max_value=item[3];spin.allow_greater=item[0] not in ["str","dex","con","int","wis","cha"];spin.allow_lesser=spin.allow_greater;spin.step=1;spin.value=float(editor.document.stats.get(item[0],0));spin.size_flags_horizontal=Control.SIZE_EXPAND_FILL;spin.custom_minimum_size.x=85;numbers.add_child(spin);fields[item[0]]=spin
  editor.rules_tools.attach(numbers,item[0])
  spin.get_line_edit().focus_entered.connect(func():editor.epoch+=1)
  spin.value_changed.connect(func(v):
   if item[0]=="morale":editor.identity_tools.race_edit("morale",clampi(int(v),2,20));sync_identity()
   else:edit(item[0],v))
 if character:
  var class_bar:=HBoxContainer.new();body.add_child(class_bar);caption(class_bar,"Classes")
  class_choice=OptionButton.new();class_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL;class_bar.add_child(class_choice);fields.class_choice=class_choice
  for id in editor.catalogs.classes:class_choice.add_item(str(id).capitalize());class_choice.set_item_metadata(class_choice.item_count-1,id)
  var add:=Button.new();add.text="Add";class_bar.add_child(add);fields.add_class=add;add.pressed.connect(func():add_class(str(class_choice.get_item_metadata(class_choice.selected))))
  classes_box=VBoxContainer.new();classes_box.add_theme_constant_override("separation",3);body.add_child(classes_box);render_classes()
 editor.label(body,"Combat & defenses",15)
 for key in editor.document.creature.combat:
  if key in ["hpMode","hitDice","hpRangeMin","hpRangeMax","hpRangeModifier","lessThanOneHitDie"]:continue
  editor.combat_fields.field(["creature","combat",key],editor.document.creature.combat[key])
 editor.rules_tools.refresh()
 card.set_slot(0,true,0,Color("d7b66b"),true,0,Color("72c9e8"));set_editable(not editor.client.busy);editor.rules_tools.refresh()
func caption(parent:Node,title:String):
 var text:=Label.new();text.text=title+":";parent.add_child(text)
func edit(key:String,value):
 editor.edit_value(["stats",key],value);editor.refresh_timer.stop();editor.rules_tools.refresh()
func sync_identity():
 set_editable(not editor.client.busy)
func update_hp_summary():
 if not fields.has("hp_summary") or not is_instance_valid(fields.hp_summary):return
 var draft:Dictionary=editor.document.duplicate(true);draft.creature.combat.hpMode="roll"
 var result:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"hp","draft":draft})))
 fields.hp_summary.text=str(result.summary)
func render_classes():
 editor.clear(classes_box)
 for key in fields.keys():
  if str(key).begins_with("class_") and key!="class_choice":fields.erase(key)
 var rows:Array=editor.document.get("classes",[])
 if rows.is_empty():
  var empty:=Label.new();empty.text="None";classes_box.add_child(empty)
 for i in rows.size():
  var line:=HBoxContainer.new();classes_box.add_child(line)
  var name:=Label.new();name.text=str(rows[i].id).capitalize();name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(name)
  caption(line,"Level");var spin:=SpinBox.new();spin.min_value=1;spin.max_value=40;spin.step=1;spin.value=rows[i].level;line.add_child(spin);fields["class_level_"+str(i)]=spin
  spin.get_line_edit().focus_entered.connect(func():editor.epoch+=1)
  spin.value_changed.connect(func(v):editor.edit_value(["classes",i,"level"],int(v));editor.refresh_timer.stop();editor.rules_tools.refresh())
  var remove:=Button.new();remove.text="Remove…";line.add_child(remove);fields["class_remove_"+str(i)]=remove;remove.pressed.connect(func():confirm_remove(i))
 set_editable(not editor.client.busy);editor.rules_tools.refresh()
func add_class(id:String):
 if editor.client.busy:return
 var rows:Array=editor.document.get("classes",[]).duplicate(true)
 for entry in rows:
  if entry.id==id:editor.status.text="That class is already assigned.";return
 rows.append({"id":id,"level":1});editor.epoch+=1;editor.edit_value(["classes"],rows);editor.refresh_timer.stop();render_classes()
func confirm_remove(index:int):
 if editor.client.busy:return
 var dialog:=ConfirmationDialog.new();dialog.dialog_text="Remove "+str(editor.document.classes[index].id).capitalize()+"?";add_child(dialog)
 dialog.confirmed.connect(func():remove_class(index);dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()
func remove_class(index:int):
 if editor.client.busy:return
 var rows:Array=editor.document.classes.duplicate(true);rows.remove_at(index);editor.epoch+=1;editor.edit_value(["classes"],rows);editor.refresh_timer.stop();render_classes()
func set_editable(enabled:bool):
 for c in fields.values():
  if not is_instance_valid(c):continue
  if c is BaseButton:c.disabled=not enabled
  elif c is LineEdit or c is SpinBox or c is TextEdit:c.editable=enabled
 if fields.has("species") and is_instance_valid(fields.species):fields.species.editable=enabled and editor.document.get("raceId","unspecified")=="unspecified"

func resize_card(requested:Vector2,card:GraphNode):
 card.size=requested.max(card.get_combined_minimum_size());node_size=card.size
