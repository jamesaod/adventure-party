extends Control
signal closed
signal activated(definition:Dictionary)
var blocker:ColorRect
var fit_slot:="main"
var fit_step:=0.005
var fit_axes:MeshInstance3D
var built_fits:Dictionary={}
var built_mounts:Dictionary={}
var client:Node
var document:Dictionary={}
var catalogs:Dictionary={}
var mob_id:=""
var revision:=""
var fits:Dictionary={}
var dirty:=false
var status:Label
var list:OptionButton
var tabs:TabContainer
var toolbar:Container
var world:Node3D
var viewport:SubViewport
var camera_focus:Variant=null
var camera:Camera3D
var actor:Node3D
var timeline:HSlider
var playing:=false
var selected_action:="idle"
var orbit:=0.0
var elevation:=0.35
var zoom:=4.0
var clock:=0.0
var action_picker:OptionButton
var clip_picker:OptionButton
var variants:OptionButton
var range_fields:Dictionary={}
var edit_id:LineEdit
var replace:CheckBox
var modal:ConfirmationDialog
var pending_close:=false
func _ready():
 theme=Theme.new();theme.default_font=SystemFont.new();theme.default_font_size=15
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 client=preload("res://workshop_client.gd").new();add_child(client)
 var background:=ColorRect.new();background.color=Color("101722");background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
 var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(margin)
 for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,16)
 var box:=VBoxContainer.new();margin.add_child(box)
 var heading:=Label.new();heading.text="MOB WORKSHOP";heading.add_theme_font_size_override("font_size",24);box.add_child(heading)
 toolbar=HFlowContainer.new();box.add_child(toolbar)
 list=OptionButton.new();list.custom_minimum_size.x=240;toolbar.add_child(list)
 add_button(toolbar,"Open",open_selected);add_button(toolbar,"Save draft",func():perform("save"));add_button(toolbar,"Build preview",func():perform("preview"));add_button(toolbar,"Use in combat",func():perform("activate"));add_button(toolbar,"Back",leave)
 var files:=HFlowContainer.new();box.add_child(files)
 edit_id=LineEdit.new();edit_id.placeholder_text="Stable ID for import / copy";edit_id.custom_minimum_size.x=250;files.add_child(edit_id)
 add_button(files,"Import project ZIP",func():choose_file("import",["*.zip ; Workshop project"]));add_button(files,"Export ZIP",func():choose_file("export",["*.zip ; Workshop project"],true));add_button(files,"Save copy",clone_project);add_button(files,"New GLB",func():choose_file("model",["*.glb ; Embedded GLB model"]))
 replace=CheckBox.new();replace.text="Replace saved project on import";files.add_child(replace)
 var split:=HSplitContainer.new();split.size_flags_vertical=Control.SIZE_EXPAND_FILL;split.split_offset=650;box.add_child(split)
 var left:=VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;split.add_child(left)
 var frame:=SubViewportContainer.new();frame.stretch=true;frame.custom_minimum_size=Vector2(360,300);frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;left.add_child(frame)
 viewport=SubViewport.new();viewport.size=Vector2i(650,500);viewport.own_world_3d=true;frame.add_child(viewport)
 world=Node3D.new();viewport.add_child(world);world.add_child(preload("res://daylight.gd").new())
 var floor:=MeshInstance3D.new();floor.mesh=PlaneMesh.new();floor.mesh.size=Vector2(12,12);var mat:=StandardMaterial3D.new();mat.albedo_color=Color("4b555a");floor.material_override=mat;world.add_child(floor)
 create_fit_axes()
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;world.add_child(camera);update_camera()
 frame.gui_input.connect(view_input)
 var controls:=HBoxContainer.new();left.add_child(controls)
 add_button(controls,"Play / pause",func():playing=not playing)
 add_button(controls,"Frame model",func():camera_focus=null;zoom=maxf(1.0,float(document.get("height",1.85))*0.4921259843*2.4);update_camera())
 timeline=HSlider.new();timeline.step=0.001;timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL;controls.add_child(timeline)
 timeline.value_changed.connect(scrub)
 var help:=Label.new();help.text="Right-drag: orbit • Wheel: zoom • Build preview after editing";left.add_child(help)
 tabs=TabContainer.new();tabs.custom_minimum_size.x=440;tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL;split.add_child(tabs)
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.custom_minimum_size.y=44;box.add_child(status)
 modal=ConfirmationDialog.new();modal.dialog_text="Discard unsaved changes?";add_child(modal);modal.confirmed.connect(discard_and_close)
 blocker=ColorRect.new();blocker.color=Color(0,0,0,0.18);blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);blocker.mouse_filter=Control.MOUSE_FILTER_STOP;blocker.visible=false;add_child(blocker)
 await refresh_library()
func add_button(parent:Node,title:String,callback:Callable)->Button:
 var b:=Button.new();b.text=title;parent.add_child(b);b.pressed.connect(callback);return b
func message(text:String):status.text=text
func busy(value:bool):
 if is_instance_valid(blocker):blocker.visible=value
 if value:get_viewport().gui_release_focus()
 for control in toolbar.get_children():
  if control is BaseButton:control.disabled=value
 tabs.mouse_filter=Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP
func service_request(request:Dictionary)->Dictionary:
 if client.busy:message("Please wait for the current operation.");return {}
 busy(true);message("Working… "+str(request.op))
 if not request.get("incrementalPreview",false):playing=false
 var response:Dictionary=await client.request(request)
 busy(false)
 if not response.get("ok",false):message(str(response.get("error","Operation failed")));return {}
 return response.result
func refresh_library():
 var result:=await service_request({"op":"list"})
 if result.is_empty():return
 catalogs=result;list.clear()
 for item in result.entries:
  list.add_item(item.name+(" • draft" if item.saved else ""));list.set_item_metadata(list.item_count-1,item.id)
  if item.id==mob_id:list.select(list.item_count-1)
 message("Open a repository MOB, resume a saved project, or import a Workshop ZIP.")
func accept(result:Dictionary):
 if not result.has("pack"):return
 if mob_id!=result.pack.id:camera_focus=null
 mob_id=result.pack.id;revision=result.revision;document=result.pack.draft;fits=result.get("fits",{});dirty=false;edit_id.text=mob_id
 rebuild_tabs()
 message("Draft saved/opened. "+("Combat blockers: "+"; ".join(result.issues) if not result.get("issues",[]).is_empty() else "Ready to build preview."))
func open_selected():
 if dirty:message("Save your draft before opening another MOB.");return
 if list.selected<0:return
 var result:=await service_request({"op":"open","id":list.get_item_metadata(list.selected)})
 if not result.is_empty():accept(result);await perform("preview")
func perform(op:String):
 if document.is_empty():message("Open a project first.");return
 var result:Dictionary
 if op=="preview":
  result=await service_request({"op":"preview","id":mob_id,"revision":revision,"draft":document,"fits":fits})
  if result.is_empty():return
 else:
  var saved:=await service_request({"op":"save","id":mob_id,"revision":revision,"draft":document,"fits":fits})
  if saved.is_empty():return
  accept(saved)
  if op=="save":return
  result=await service_request({"op":op,"id":mob_id})
  if result.is_empty():return
  accept(result)
 if result.has("build"):
  var loaded:=preload("res://workshop_assets.gd").open_generation(result.build.manifest)
  if loaded.is_empty():message("Generated assets did not pass runtime validation.");return
  if is_instance_valid(actor):actor.free()
  actor=preload("res://actor.gd").new();world.add_child(actor);actor.setup(loaded.scene,loaded.definition,0);actor.paused=true;actor.workshop_preview=true
  built_fits=fits.duplicate(true);built_mounts.clear()
  for slot in actor.equipment:built_mounts[slot]=actor.equipment[slot].fit
  selected_action="idle";clock=0;play_action("idle")
  if camera_focus==null:zoom=maxf(1,float(document.height)*0.4921259843*2.4)
  update_camera()
  if op=="activate":activated.emit(loaded.definition);message("Saved and activated for new encounters. Existing battles are unchanged.")
  else:message("Preview updated. Unsaved edits remain unsaved; use Save draft to retain them.")
func choose_file(op:String,filters:PackedStringArray,save:bool=false):
 if client.busy:return
 if dirty and op in ["import","animation","model"]:message("Save changes before importing.");return
 var dialog:=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE;dialog.filters=filters;dialog.use_native_dialog=true;add_child(dialog)
 dialog.file_selected.connect(func(file):handle_file(op,file);dialog.queue_free())
 dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(0.8)
func handle_file(op:String,file:String):
 var request:Dictionary={"op":op,"file":file,"id":mob_id,"revision":revision}
 if op in ["import","model"]:request.id=edit_id.text.strip_edges();request.replace=replace.button_pressed
 if op=="export":
  var saved:=await service_request({"op":"save","id":mob_id,"revision":revision,"draft":document,"fits":fits})
  if saved.is_empty():return
  accept(saved)
 var result:=await service_request(request)
 if result.is_empty():return
 if result.has("pack"):accept(result);await perform("preview")
 else:
  var reopened:=await service_request({"op":"open","id":mob_id})
  if not reopened.is_empty():accept(reopened)
  message("Exported project to "+file)
func clone_project():
 if dirty:message("Save changes before making a copy.");return
 if mob_id.is_empty():return
 var result:=await service_request({"op":"clone","id":mob_id,"newId":edit_id.text.strip_edges()})
 if not result.is_empty():accept(result);await refresh_library()
func leave():
 if client.busy:return
 if dirty:pending_close=true;modal.popup_centered();return
 closed.emit()
func tab(title:String)->VBoxContainer:
 var scroll:=ScrollContainer.new();scroll.name=title;tabs.add_child(scroll)
 var content:=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",8);scroll.add_child(content);return content
func label(parent:Node,title:String):
 var l:=Label.new();l.text=title;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l)
func field(parent:Node,object:Variant,key:Variant,title:String):
 var value=object[key];var row:=HBoxContainer.new();parent.add_child(row)
 var l:=Label.new();l.text=title;l.custom_minimum_size.x=150;l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(l)
 if value is bool:
  var input:=CheckBox.new();input.button_pressed=value;row.add_child(input);input.toggled.connect(func(v):object[key]=v;dirty=true)
 elif value is float or value is int:
  var input:=SpinBox.new();input.allow_greater=true;input.allow_lesser=true;input.min_value=-100000;input.max_value=100000;input.step=0.01;input.value=value;input.custom_minimum_size.x=130;row.add_child(input);input.value_changed.connect(func(v):object[key]=v;dirty=true)
 elif value is String:
  var input:=LineEdit.new();input.text=value;input.size_flags_horizontal=Control.SIZE_EXPAND_FILL;input.custom_minimum_size.x=160;row.add_child(input);input.text_changed.connect(func(v):object[key]=v;dirty=true)
 else:
  var input:=LineEdit.new();input.text=JSON.stringify(value);input.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(input);input.text_submitted.connect(func(v):set_json(object,key,v))
func form(parent:Node,value:Variant,depth:int=0):
 if depth>8:return
 if value is Array and value.size()>100:
  label(parent,"Large authored data preserved ("+str(value.size())+" entries). Edit through the original project archive.");return
 if value is Dictionary:
  for key in value:
   if value[key] is Dictionary or value[key] is Array:
    var container:=VBoxContainer.new();parent.add_child(container)
    var toggle:=CheckButton.new();toggle.text=str(key);container.add_child(toggle)
    var body:=VBoxContainer.new();container.add_child(body);body.visible=false
    toggle.toggled.connect(func(on):body.visible=on)
    form(body,value[key],depth+1)
    if value[key] is Array:add_array_tools(body,value[key])
   else:field(parent,value,key,str(key))
 elif value is Array:
  for i in value.size():
   if value[i] is Dictionary or value[i] is Array:label(parent,"Entry "+str(i+1));form(parent,value[i],depth+1)
   else:field(parent,value,i,str(i))
func add_array_tools(parent:Node,value:Array):
 var editor:=TextEdit.new();editor.placeholder_text="JSON object/value for a new entry";editor.custom_minimum_size.y=70;parent.add_child(editor)
 add_button(parent,"Add entry",func():append_json(value,editor.text))
 add_button(parent,"Remove last entry",func():remove_last(value))
func rebuild_tabs():
 for child in tabs.get_children():child.free()
 var model:=tab("Model")
 for key in ["name","height","modelUpAxis","raceId","gender","templateType"]:
  if document.has(key):field(model,document,key,key)
 label(model,"Source model: "+str(document.get("model",{}).get("file","")))
 label(model,"Original source bytes are retained. Import a Workshop ZIP to bring a model and authored clips across.")
 if document.has("modelAppearance"):
  label(model,"Body hue, contrast and brightness use the original browser shader equations. Build preview to apply.")
  form(model,document.modelAppearance)
 form(model,document.checks)
 var animation:=tab("Animations")
 clip_picker=OptionButton.new();animation.add_child(clip_picker)
 for clip in document.clips:clip_picker.add_item(clip.name)
 clip_picker.item_selected.connect(func(index):select_clip(index))
 action_picker=OptionButton.new();animation.add_child(action_picker)
 for slot in catalogs.slots:action_picker.add_item(slot[1]);action_picker.set_item_metadata(action_picker.item_count-1,slot[0])
 action_picker.item_selected.connect(func(_index):select_assignment())
 variants=OptionButton.new();animation.add_child(variants);variants.item_selected.connect(func(_index):load_assignment())
 range_fields={"start":0.0,"end":1.0,"speed":1.0,"loop":false,"mode":"animation","bow_markers":false,"draw":0.0,"release":1.0}
 for key in range_fields:field(animation,range_fields,key,key)
 add_button(animation,"Assign / replace selected",assign_range)
 add_button(animation,"Add death alternative",func():assign_range(true))
 add_button(animation,"Remove selected assignment",remove_assignment)
 add_button(animation,"Preview selected action",func():var key:String=action_picker.get_item_metadata(action_picker.selected);play_action(key+("__variant_"+str(variants.selected) if variants.selected>0 else "")))
 add_button(animation,"Preview source clip",func():play_action("clip__"+str(clip_picker.selected)))
 add_button(animation,"Import animation GLB / FBX / JSON",func():choose_file("animation",["*.glb,*.fbx,*.json ; Animation source"]))
 select_assignment()
 var equipment:=tab("Equipment")
 label(equipment,"Live hand fitting: red X, green Y, blue Z. Position is in the original rig's hand-local units; rotation steps are degrees.")
 var choose_slot:=OptionButton.new();choose_slot.add_item("Main hand");choose_slot.add_item("Off hand");choose_slot.select(0 if fit_slot=="main" else 1);equipment.add_child(choose_slot)
 choose_slot.item_selected.connect(func(i):fit_slot="main" if i==0 else "off")
 var step:=SpinBox.new();step.min_value=0.0001;step.max_value=1;step.step=0.0001;step.value=fit_step;equipment.add_child(step);step.value_changed.connect(func(v):fit_step=v)
 for axis in 3:
  var row:=HBoxContainer.new();equipment.add_child(row)
  add_button(row,["X","Y","Z"][axis]+" -",func():nudge_fit(axis,-fit_step,false))
  add_button(row,["X","Y","Z"][axis]+" +",func():nudge_fit(axis,fit_step,false))
  add_button(row,"Rotate -1",func():nudge_fit(axis,-1,true))
  add_button(row,"Rotate +1",func():nudge_fit(axis,1,true))
 add_button(equipment,"Focus selected hand",focus_hand)
 add_button(equipment,"Save reusable hand calibration",func():calibrate_hand("capture"))
 add_button(equipment,"Clear calibration / reset current grip",func():calibrate_hand("reset"))
 for slot in ["main","off","shield","back"]:
  label(equipment,slot.capitalize())
  var pick:=OptionButton.new();pick.add_item("none");pick.set_item_metadata(0,"none");equipment.add_child(pick)
  var choices:Array=(catalogs.offWeapons if slot=="off" else catalogs.weapons) if slot in ["main","off"] else (catalogs.shields if slot=="shield" else catalogs.back)
  for item in choices:
   pick.add_item(item.label);pick.set_item_metadata(pick.item_count-1,item.id)
   if item.id==document.equipment.get(slot,""):pick.select(pick.item_count-1)
  pick.item_selected.connect(func(index):change_equipment(slot,pick.get_item_metadata(index)))
  if fits.get(slot)!=null:form(equipment,fits[slot])
 label(equipment,"Fit positions / rotation / size and saved hand calibration remain per model and item. Build preview to apply.")
 var hands:=tab("Hand / Flail")
 label(hands,"Primary hand corrections are applied after the authored pose, without accumulating. Build preview after edits.")
 if not document.equipment.has("primaryHandPose"):document.equipment.primaryHandPose={"wrist":[0.0,0.0,0.0],"curl":[0.0,0.0,0.0,0.0,0.0],"axis":"z","opposition":0.0}
 var presets:Dictionary={"Authored":[0,0,0,0,0],"Relaxed":[12,15,18,20,10],"Shaft":[45,55,60,65,30],"Tight":[65,75,80,85,45]}
 for preset in presets:
  add_button(hands,preset,func():document.equipment.primaryHandPose.curl=presets[preset].duplicate();dirty=true;rebuild_tabs())
 form(hands,document.equipment.primaryHandPose)
 label(hands,"Flail physics: original length/mass tuning and loop/contact solver. Rebuild regenerates native previews for authored actions.")
 if not document.has("flailPhysics"):document.flailPhysics={"version":1,"tuning":{"length":0.5,"mass":1.5},"bakes":{}}
 form(hands,document.flailPhysics.tuning)
 add_button(hands,"Rebuild hand / flail preview",func():perform("preview"))
 var stats:=tab("Creature")
 form(stats,document.stats)
 for key in ["classes","capabilities","creature"]:
  if document.has(key):
   label(stats,key);form(stats,document[key])
   if document[key] is Array:add_array_tools(stats,document[key])
 var inventory:=tab("Inventory")
 var item_picker:=OptionButton.new();inventory.add_child(item_picker)
 for item in catalogs.items:item_picker.add_item(str(item.name));item_picker.set_item_metadata(item_picker.item_count-1,item.id)
 var quantity:=SpinBox.new();quantity.min_value=1;quantity.max_value=9999;quantity.step=1;quantity.value=1;inventory.add_child(quantity)
 add_button(inventory,"Add catalog item",func():add_inventory(item_picker.get_item_metadata(item_picker.selected),int(quantity.value)))
 label(inventory,"Original inventory rows and weapon-loadout definitions. Fields retain their original IDs and schema.")
 for key in ["inventoryItems","weaponLoadouts"]:
  if not document.has(key):continue
  label(inventory,key);form(inventory,document[key])
  if document[key] is Array:add_array_tools(inventory,document[key])
 var advanced:=tab("Advanced")
 label(advanced,"Full authoring fields except animation key samples. Imported keys are preserved by the service. Validate by saving.")
 for key in document:
  if key in ["clips","assignments","stats","creature","inventoryItems","weaponLoadouts","equipment","flailPhysics"]:continue
  if document[key] is Dictionary or document[key] is Array:label(advanced,key);form(advanced,document[key])
 
func select_clip(index:int):
 if index<0 or index>=document.clips.size():return
 range_fields.start=0.0;range_fields.end=document.clips[index].duration;range_fields.release=range_fields.end;refresh_range_controls()
 message("Selected "+document.clips[index].name+". Enter the desired range; build to refresh preview.")
func select_assignment():
 variants.clear();var key:String=action_picker.get_item_metadata(action_picker.selected)
 for i in document.assignments.get(key,[]).size():variants.add_item("Assignment "+str(i+1))
 load_assignment()
func load_assignment():
 var key:String=action_picker.get_item_metadata(action_picker.selected)
 if variants.selected<0:return
 var a:Dictionary=document.assignments[key][variants.selected]
 for i in document.clips.size():
  if document.clips[i].id==a.clipId:clip_picker.select(i)
 for name in ["start","end","speed","loop","mode"]:range_fields[name]=a.get(name,"animation" if name=="mode" else (false if name=="loop" else 1.0))
 range_fields.bow_markers=a.has("bowTiming");range_fields.draw=a.get("bowTiming",{}).get("draw",a.start);range_fields.release=a.get("bowTiming",{}).get("release",a.end)
 refresh_range_controls()
func refresh_range_controls():
 var content=action_picker.get_parent()
 for row in content.get_children():
  if row is HBoxContainer and row.get_child_count()==2:
   var key:String=row.get_child(0).text
   if not range_fields.has(key):continue
   var control=row.get_child(1)
   if control is SpinBox:control.set_value_no_signal(float(range_fields[key]))
   elif control is CheckBox:control.set_pressed_no_signal(bool(range_fields[key]))
   elif control is LineEdit:control.text=str(range_fields[key])
func assign_range(append:bool=false):
 if clip_picker.selected<0:return
 var key:String="death" if append else action_picker.get_item_metadata(action_picker.selected)
 var a:Dictionary={"clipId":document.clips[clip_picker.selected].id,"start":range_fields.start,"end":range_fields.end,"speed":range_fields.speed,"loop":range_fields.loop,"mode":range_fields.mode}
 if a.mode=="pose":a.end=a.start;a.loop=false
 if range_fields.bow_markers:a.bowTiming={"draw":range_fields.draw,"release":range_fields.release}
 if not document.assignments.has(key):document.assignments[key]=[]
 if append or document.assignments[key].is_empty():document.assignments[key].append(a)
 else:document.assignments[key][maxi(0,variants.selected)]=a
 dirty=true;select_assignment();message("Assignment edited. Save / build to validate.")
func play_action(action:String):
 if not is_instance_valid(actor):message("Build a preview first.");return
 if not actor.definition.assignments.has(action):message("Build preview to include this action.");return
 selected_action=action;actor.set_action(action);clock=0;actor.paused=true
 var a:Dictionary=actor.definition.assignments[action];timeline.max_value=maxf(0.001,(float(a.end)-float(a.start))/float(a.get("speed",1)));timeline.value=0
func _process(delta:float):
 update_fit_axes()
 if playing and is_instance_valid(actor):
  var assignment:Dictionary=actor.definition.assignments.get(selected_action,{})
  if assignment.get("loop",true):clock=fposmod(clock+delta,maxf(0.001,timeline.max_value))
  else:
   clock=minf(clock+delta,timeline.max_value)
   if clock>=timeline.max_value:playing=false
  timeline.value=clock
func update_camera():
 camera.size=zoom;var target:Vector3=camera_focus if camera_focus!=null else Vector3(0,zoom*0.22,0)
 camera.position=target+Vector3(sin(orbit)*cos(elevation),sin(elevation),cos(orbit)*cos(elevation))*10;camera.look_at(target)
func view_input(event:InputEvent):
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:orbit-=event.relative.x*0.01;elevation=clampf(elevation+event.relative.y*0.01,-0.2,1.4);update_camera()
 if event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(0.15,zoom*0.9)
  elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(30,zoom/0.9)
  update_camera()

func scrub(value:float):
 clock=value
 if is_instance_valid(actor):actor.clock=clock;actor.sample()
func discard_and_close():
 dirty=false
 if pending_close:closed.emit()
func set_json(object:Variant,key:Variant,value:String):
 var parser:=JSON.new()
 if parser.parse(value)==OK:object[key]=parser.data;dirty=true
 else:message("Invalid JSON: "+parser.get_error_message())
func append_json(value:Array,text:String):
 var parser:=JSON.new()
 if parser.parse(text)==OK:value.append(parser.data);dirty=true;rebuild_tabs()
 else:message("Invalid JSON: "+parser.get_error_message())
func remove_last(value:Array):
 if not value.is_empty():value.pop_back();dirty=true;rebuild_tabs()
func remove_assignment():
 var key:String=action_picker.get_item_metadata(action_picker.selected)
 if document.assignments.has(key) and variants.selected>=0:document.assignments[key].remove_at(variants.selected);dirty=true;select_assignment()

func change_equipment(slot:String,item:String):
 var result:=await service_request({"op":"equipment","id":mob_id,"revision":revision,"draft":document,"fits":fits,"slot":slot,"item":item})
 if not result.is_empty():accept(result)

func _unhandled_key_input(event:InputEvent):
 if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
  get_viewport().set_input_as_handled();leave()

func add_inventory(id:String,quantity:int):
 if quantity<1 or quantity>9999:message("Quantity must be 1 to 9999.");return
 if not document.has("inventoryItems"):document.inventoryItems=[]
 for item in document.inventoryItems:
  if item.id==id:
   if int(item.quantity)+quantity>9999:message("Maximum quantity is 9999.");return
   item.quantity+=quantity;dirty=true;rebuild_tabs();return
 document.inventoryItems.append({"id":id,"quantity":quantity,"location":"back"});dirty=true;rebuild_tabs()

func create_fit_axes():
 fit_axes=MeshInstance3D.new();var lines:=ImmediateMesh.new();fit_axes.mesh=lines
 var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.vertex_color_use_as_albedo=true;material.no_depth_test=true;fit_axes.material_override=material
 lines.surface_begin(Mesh.PRIMITIVE_LINES)
 for i in 3:
  lines.surface_set_color([Color.RED,Color.GREEN,Color.DODGER_BLUE][i]);lines.surface_add_vertex(Vector3.ZERO)
  var endpoint:=Vector3.ZERO;endpoint[i]=1;lines.surface_add_vertex(endpoint)
 lines.surface_end();world.add_child(fit_axes);fit_axes.visible=false
func update_fit_axes():
 if not is_instance_valid(fit_axes):return
 fit_axes.visible=is_instance_valid(actor) and actor.equipment.has(fit_slot) and fits.get(fit_slot)!=null
 if not fit_axes.visible:return
 var mount:Dictionary=actor.equipment[fit_slot]
 var bone:Transform3D=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)
 var p:Array=fits[fit_slot].position
 fit_axes.global_transform=Transform3D(bone.basis.orthonormalized().scaled(Vector3.ONE*zoom*0.07),bone*Vector3(p[0],p[1],p[2]))
func nudge_fit(axis:int,amount:float,rotate:bool):
 if fits.get(fit_slot)==null:message("Choose and fit a weapon first.");return
 var key:="rotation" if rotate else "position"
 fits[fit_slot][key][axis]+=amount
 if not rotate:fits[fit_slot][key][axis]=clampf(fits[fit_slot][key][axis],-20,20)
 else:fits[fit_slot][key][axis]=clampf(fits[fit_slot][key][axis],-180,180)
 dirty=true
 if is_instance_valid(actor) and built_mounts.has(fit_slot) and built_fits.get(fit_slot)!=null:
  var before:Dictionary=built_fits[fit_slot];var after:Dictionary=fits[fit_slot]
  if before.get("rightHand","")==after.get("rightHand","") and before.get("shaftRollDegrees",0)==after.get("shaftRollDegrees",0):
   var a:Array=before.rotation;var b:Array=after.rotation
   var old_basis:=Basis.from_euler(Vector3(deg_to_rad(a[0]),deg_to_rad(a[1]),deg_to_rad(a[2])),EULER_ORDER_XYZ)
   var new_basis:=Basis.from_euler(Vector3(deg_to_rad(b[0]),deg_to_rad(b[1]),deg_to_rad(b[2])),EULER_ORDER_XYZ)
   var delta:Basis=(new_basis*old_basis.inverse()).scaled(Vector3.ONE*float(after.sizePercent)/float(before.sizePercent))
   var p:Array=before.position;var q:Array=after.position
   actor.equipment[fit_slot].fit=Transform3D(delta,Vector3(q[0],q[1],q[2])-delta*Vector3(p[0],p[1],p[2]))*built_mounts[fit_slot]
   actor.sample()
 rebuild_tabs();message("Fit edited. Live hand preview updated; save/build validates and persists it.")
func calibrate_hand(action:String):
 if document.is_empty():return
 await perform("save")
 if dirty:return
 var result:=await service_request({"op":"calibration","id":mob_id,"revision":revision,"slot":fit_slot,"action":action})
 if not result.is_empty():accept(result);await perform("preview")

func focus_hand():
 update_fit_axes()
 if fit_axes.visible:camera_focus=fit_axes.global_position;zoom=0.35;update_camera()
 else:message("Build a preview with a weapon in this hand first.")
