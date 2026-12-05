extends Node
# Compact Identity fields live on the canvas. Original browser rules own race/morale.
var editor:Control
var fields:Dictionary={}
var grid:GridContainer
func populate(card:GraphNode):
 fields.clear()
 for child in card.get_children():card.remove_child(child);child.queue_free()
 card.custom_minimum_size.x=320
 var panel:=StyleBoxFlat.new();panel.bg_color=Color("10283f");panel.border_color=Color("796e52");panel.set_border_width_all(1);panel.set_corner_radius_all(4);panel.content_margin_left=12;panel.content_margin_right=12;panel.content_margin_top=6;panel.content_margin_bottom=8
 card.add_theme_stylebox_override("panel",panel)
 card.add_theme_stylebox_override("panel_selected",panel)
 grid=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",3);card.add_child(grid)
 var name_input:=LineEdit.new();name_input.text=str(editor.document.get("name",""));row("Name",name_input,"name")
 name_input.text_changed.connect(func(v):edit("name",v))
 var races:Array=[]
 for race in editor.catalogs.races:races.append([race.id,race.label])
 choice("Race","raceId",races,func(v):race_edit("race",v))
 choice("Gender","gender",editor.catalogs.genders,func(v):edit("gender",v))
 choice("Type","templateType",[["mob","MOB"],["character","Character"]],func(v):edit("templateType",v))
 var morale_row:=HBoxContainer.new();row("Morale",morale_row,"")
 var override_box:=CheckBox.new();override_box.text="Override";override_box.button_pressed=editor.document.get("moraleOverride")!=null;morale_row.add_child(override_box);fields.moraleOverride=override_box
 var spin:=SpinBox.new();spin.min_value=2;spin.max_value=20;spin.step=1;spin.value=float(editor.document.stats.morale);spin.size_flags_horizontal=Control.SIZE_EXPAND_FILL;morale_row.add_child(spin);fields.morale=spin
 override_box.toggled.connect(func(v):race_edit("morale",int(spin.value) if v else null))
 spin.value_changed.connect(func(v):race_edit("morale",int(v)))
 card.set_slot(0,true,0,Color("d7b66b"),true,0,Color("72c9e8"))
 set_editable(not editor.client.busy)
func row(title:String,control:Control,key:String):
 var caption:=Label.new();caption.text=title+":";grid.add_child(caption)
 control.size_flags_horizontal=Control.SIZE_EXPAND_FILL;control.custom_minimum_size.x=210;grid.add_child(control)
 if not key.is_empty():fields[key]=control
 if control is LineEdit:control.focus_entered.connect(func():editor.epoch+=1)
func choice(title:String,key:String,options:Array,changed:Callable):
 var pick:=OptionButton.new();pick.fit_to_longest_item=false
 var value=editor.document.get(key,"");var found:=false
 for option in options:
  pick.add_item(str(option[1]));pick.set_item_metadata(pick.item_count-1,option[0])
  if option[0]==value:pick.select(pick.item_count-1);found=true
 if not found:pick.add_item(str(value));pick.set_item_metadata(pick.item_count-1,value);pick.select(pick.item_count-1)
 row(title,pick,key)
 pick.item_selected.connect(func(i):editor.epoch+=1;changed.call(pick.get_item_metadata(i)))
func edit(key:String,value):
 editor.edit_value([key],value);keep_canvas()
func keep_canvas():
 # Identity changes no graph structure. Keep input instances, focus and caret intact.
 editor.refresh_timer.stop()
 var root=editor.graph.get_node_or_null("mob")
 if root:root.title=str(editor.document.name);root.get_child(0).text=str(editor.document.raceId)
func race_edit(kind:String,value):
 if editor.client.busy:return
 var result:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"graph-race-edit","draft":editor.document,"kind":kind,"value":value})))
 editor.edit_transaction([{"path":["raceId"],"value":result.raceId},{"path":["moraleOverride"],"value":result.moraleOverride},{"path":["stats","morale"],"value":result.morale},{"path":["stats","species"],"value":result.species}])
 keep_canvas()
 fields.moraleOverride.set_pressed_no_signal(result.moraleOverride!=null)
 fields.morale.set_value_no_signal(result.morale)
 set_editable(true)
func set_editable(enabled:bool):
 for field in fields.values():
  if not is_instance_valid(field):continue
  if field is BaseButton:field.disabled=not enabled
  elif field is LineEdit or field is SpinBox:field.editable=enabled
 if fields.has("morale") and is_instance_valid(fields.morale):fields.morale.editable=enabled and editor.document.get("moraleOverride")!=null
