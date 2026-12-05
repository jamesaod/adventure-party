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
 choice("Type","templateType",[["mob","MOB"],["character","Character"]],func(v):set_type(v))
 var morale_row:=HBoxContainer.new();row("Morale",morale_row,"")
 var override_box:=CheckBox.new();override_box.text="Override";override_box.button_pressed=editor.document.get("moraleOverride")!=null;morale_row.add_child(override_box);fields.moraleOverride=override_box
 var spin:=SpinBox.new();spin.min_value=2;spin.max_value=20;spin.step=1;spin.value=float(editor.document.stats.morale);spin.size_flags_horizontal=Control.SIZE_EXPAND_FILL;morale_row.add_child(spin);fields.morale=spin
 override_box.toggled.connect(func(v):race_edit("morale",int(spin.value) if v else null))
 spin.value_changed.connect(func(v):race_edit("morale",int(v)))
 var body_rows:=VBoxContainer.new();card.add_child(body_rows)
 editor.body_fields.fields.clear();editor.body_fields.content=body_rows
 for key in ["size","footprint"]:
  if editor.document.creature.body.has(key):editor.body_fields.field(["creature","body",key],editor.document.creature.body[key])
 model_fields()
 card.set_slot(0,false,0,Color("d7b66b"),true,0,Color("72c9e8"))
 set_editable(not editor.client.busy)
func row(title:String,control:Control,key:String):
 var caption:=Label.new();caption.text=title+":" if not title.is_empty() else "";grid.add_child(caption)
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
 editor.live_preview.apply()
 editor.rules_tools.refresh()
 var root=editor.graph.get_node_or_null("mob")
 if root:root.title=str(editor.document.name)
func race_edit(kind:String,value):
 if editor.client.busy:return
 var result:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"graph-race-edit","draft":editor.document,"kind":kind,"value":value})))
 editor.edit_transaction([{"path":["raceId"],"value":result.raceId},{"path":["moraleOverride"],"value":result.moraleOverride},{"path":["stats","morale"],"value":result.morale},{"path":["stats","species"],"value":result.species}])
 keep_canvas()
 fields.moraleOverride.set_pressed_no_signal(result.moraleOverride!=null)
 fields.morale.set_value_no_signal(result.morale)
 set_editable(true)
 editor.characteristics_tools.sync_identity()
func set_editable(enabled:bool):
 for field in fields.values():
  if not is_instance_valid(field):continue
  if field is BaseButton:field.disabled=not enabled
  elif field is LineEdit or field is SpinBox:field.editable=enabled
 if fields.has("morale") and is_instance_valid(fields.morale):fields.morale.editable=enabled and editor.document.get("moraleOverride")!=null

func model_fields():
 var current:Dictionary=editor.document.get("model",{})
 var pick:=OptionButton.new();pick.fit_to_longest_item=false
 pick.add_item(str(current.get("label",current.get("name",current.get("file","Choose model")))))
 pick.set_item_metadata(0,"")
 for model in editor.catalogs.get("models",[]):
  pick.add_item(str(model.label));pick.set_item_metadata(pick.item_count-1,model.id)
 row("Model",pick,"model")
 var actions:=HBoxContainer.new();row("",actions,"")
 var change:=Button.new();change.text="Change";actions.add_child(change);fields.change_model=change
 change.pressed.connect(func():
  var id=str(pick.get_item_metadata(pick.selected))
  if not id.is_empty():confirm_model({"op":"repository-model","modelId":id}))
 var import_button:=Button.new();import_button.text="Import GLB…";actions.add_child(import_button);fields.import_model=import_button
 import_button.pressed.connect(import_model)
 var h:=HBoxContainer.new();row("Height",h,"")
 var total:float=float(editor.document.get("height",1.85))/.0254
 var feet:=SpinBox.new();feet.min_value=0;feet.max_value=49;feet.step=1;feet.value=floor(total/12);feet.suffix="ft";h.add_child(feet);fields.feet=feet
 var inches:=SpinBox.new();inches.min_value=0;inches.max_value=11.99;inches.step=.01;inches.value=fmod(total,12);inches.suffix="in";h.add_child(inches);fields.inches=inches
 feet.value_changed.connect(func(_v):set_height());inches.value_changed.connect(func(_v):set_height())
 choice("Up axis","modelUpAxis",[["Y","Y"],["Z","Z"]],func(v):editor.edit_transaction([{"path":["modelUpAxis"],"value":v},{"path":["checks","ground"],"value":false}]);keep_canvas())
 for item in [["hue","Hue °",-180,180,1,0],["contrast","Contrast %",0,200,100,1],["brightness","Brightness %",0,200,100,1]]:
  var spin:=SpinBox.new();spin.min_value=item[2];spin.max_value=item[3];spin.step=1;spin.value=float(editor.document.get("modelAppearance",{}).get(item[0],item[5]))*item[4];row(item[1],spin,item[0])
  spin.value_changed.connect(func(v):editor.edit_value(["modelAppearance",item[0]],v/item[4]);keep_canvas())
func set_height():
 var height:float=(fields.feet.value*12+fields.inches.value)*.0254
 if height<.2 or height>15:editor.status.text="Height must be between 0.2 and 15 metres.";return
 editor.edit_transaction([{"path":["height"],"value":height},{"path":["checks","ground"],"value":false}]);keep_canvas()
func import_model():
 if editor.client.busy:return
 var dialog:=FileDialog.new();dialog.use_native_dialog=true;dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.filters=PackedStringArray(["*.glb ; Embedded GLB model"]);add_child(dialog)
 dialog.file_selected.connect(func(file):confirm_model({"op":"model","file":file});dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.7)
func confirm_model(source:Dictionary):
 if editor.client.busy:return
 var dialog:=ConfirmationDialog.new();dialog.title="Change model";dialog.dialog_text="Replace this MOB's model? Identity, stats and inventory are retained. Animations, assignments and model-specific fits reset, as in the original Workshop. The current draft and model are saved as a recoverable revision first.";add_child(dialog)
 dialog.confirmed.connect(func():replace_model(source);dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered(Vector2i(560,220))
func replace_model(source:Dictionary):
 var operation:Dictionary=editor.payload(source.op);operation.merge(source,true);operation.replaceCurrent=true
 var result:Dictionary=await editor.request(operation)
 if result.is_empty():return
 editor.visible_clips.clear();editor.accept(result);await editor.build_preview()

func set_type(value:String):
 editor.edit_transaction([{ "path":["templateType"],"value":value},{"path":["creature","combat","hpMode"],"value":"fixed" if value=="character" else "roll"}])
 editor.refresh_timer.stop();editor.render_graph()
