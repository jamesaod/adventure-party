extends Control
# Independent UI. Only the existing file/data/asset services are shared.
signal closed
signal activated(definition:Dictionary)
const GROUPS=[
 ["Identity",["name","raceId","gender","templateType","moraleOverride"]],
 ["Model & appearance",["model","height","modelUpAxis","modelAppearance"]],
 ["Animations",["clips","assignments","flailAttackDefaults"]],
 ["Characteristics & classes",["stats","classes"]],
 ["Equipment",["equipment"]],
 ["Inventory & loadouts",["inventoryItems","weaponLoadouts"]],
 ["AI Behavior",["creature"]],
 ["Flail simulation",["flailPhysics"]],
 ["Review & metadata",["checks","capabilities","publishedSource","schema","version"]]]
var client:Node
var document:Dictionary={}
var fits:Dictionary={}
var catalogs:Dictionary={}
var mob_id:=""
var revision:=""
var dirty:=false
var graph:GraphEdit
var inspector:VBoxContainer
var status:Label
var projects:OptionButton
var palette:OptionButton
var sources:OptionButton
var search:LineEdit
var nodes:Dictionary={}
var expanded:Dictionary={}
var positions:Dictionary={}
var visible_clips:Dictionary={}
var selected:Dictionary={}
var controls:Dictionary={}
var undo_stack:Array=[]
var redo_stack:Array=[]
var epoch:=0
var layout_path:="user://mob-graph-layout-v2.json"
var rebuilding:=false
var layout_pending:=false
var refresh_timer:Timer
var world:Node3D
var camera:Camera3D
var actor:Node3D
var preview:SubViewport
var timeline:HSlider
var playing:=false
var clock:=0.0
var action:=""
var camera_zoom:=3.0
var orbit:=0.0
var elevation:=0.2
var hand_pose:Dictionary={}
var library:Dictionary={}
var source_rows:Array=[]
var editing_tools:Node
var camera_focus:Variant=null
var encounter_tools:Node
var combat_fields:Node
var body_fields:Node
var rules_tools:Node
var behavior_tools:Node
var live_preview:Node
var height_ruler:Control
var animation_previews:Node
var equipment_fitting:PanelContainer
var flail_simulator:PanelContainer
var weapon_library:PanelContainer
var animation_library:PanelContainer
var animation_tools:Node
var characteristics_tools:Node
var identity_tools:Node
var inventory_tools:Node

func _ready():
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 theme=Theme.new();theme.default_font=SystemFont.new();theme.default_font_size=14
 for type in ["Label","Button","LineEdit","CheckBox"]:theme.set_color("font_color",type,Color("efddb0"))
 for type in ["Button","OptionButton","LineEdit"]:
  var style:=StyleBoxFlat.new();style.bg_color=Color("182d44");style.border_color=Color("73694d");style.set_border_width_all(1);style.set_corner_radius_all(4);style.content_margin_left=8;style.content_margin_right=8;style.content_margin_top=5;style.content_margin_bottom=5;theme.set_stylebox("normal",type,style)
 var background:=ColorRect.new();background.color=Color("101c2c");background.mouse_filter=Control.MOUSE_FILTER_IGNORE;background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
 client=preload("res://workshop_client.gd").new();add_child(client)
 var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(margin)
 for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,10)
 var root:=VBoxContainer.new();margin.add_child(root)
 var header:=HFlowContainer.new();root.add_child(header)
 label(header,"MOB GRAPH EDITOR",22)
 projects=OptionButton.new();projects.custom_minimum_size.x=200;header.add_child(projects)
 button(header,"Open",func():
  if dirty:status.text="Save or reload before opening another MOB.";return
  if projects.selected>=0:open_project(projects.get_item_metadata(projects.selected)))
 button(header,"Save",save_project);button(header,"Reload",reload_project)
 button(header,"Import ZIP",func():choose_file("import"));button(header,"Export ZIP",func():choose_file("export"))
 button(header,"Validate",validate_project);button(header,"Use in combat",activate_project)
 button(header,"Back",leave)
 var bar:=HFlowContainer.new();root.add_child(bar)
 search=LineEdit.new();search.placeholder_text="Find / focus nodes";search.custom_minimum_size.x=200;bar.add_child(search);search.text_submitted.connect(find_node)
 button(bar,"Find",func():find_node(search.text));button(bar,"Fit canvas",fit_canvas)
 button(bar,"Undo",func():undo_edit(false));button(bar,"Redo",func():undo_edit(true))
 palette=OptionButton.new();bar.add_child(palette)
 for title in ["Inventory item","Loadout","Class","Spell","Natural attack","Trait","Animation action"]:palette.add_item(title)
 button(bar,"Add node",func():add_record(palette.selected))
 sources=OptionButton.new();sources.custom_minimum_size.x=210;bar.add_child(sources)
 button(bar,"Add clip / model",add_source)
 button(bar,"Animation Library",func():animation_library.open())
 button(bar,"Weapon Library",func():weapon_library.open())
 button(bar,"Equipment Fitting",func():equipment_fitting.open())
 button(bar,"Flail Simulator",func():flail_simulator.open())
 var split:=HSplitContainer.new();split.size_flags_vertical=Control.SIZE_EXPAND_FILL;split.split_offset=900;root.add_child(split)
 graph=GraphEdit.new();graph.zoom_min=.05;graph.size_flags_horizontal=Control.SIZE_EXPAND_FILL;graph.size_flags_vertical=Control.SIZE_EXPAND_FILL;graph.custom_minimum_size=Vector2(450,400);graph.minimap_enabled=true;split.add_child(graph)
 graph.node_selected.connect(func(node):select_node(node.name));graph.connection_request.connect(connect_nodes)
 var dock:=VSplitContainer.new();dock.custom_minimum_size.x=340;dock.split_offset=280;split.add_child(dock)
 dock.hide() # Keep the actor/animation source alive for the in-node previews.
 var preview_box:=VBoxContainer.new();dock.add_child(preview_box)
 var preview_bar:=HBoxContainer.new();preview_box.add_child(preview_bar)
 button(preview_bar,"Rebuild preview",build_preview);button(preview_bar,"Play / pause",func():playing=not playing)
 button(preview_bar,"Frame",frame_actor)
 var preview_row:=HBoxContainer.new();preview_row.size_flags_vertical=Control.SIZE_EXPAND_FILL;preview_box.add_child(preview_row)
 height_ruler=preload("res://mob_graph_height_ruler.gd").new();height_ruler.editor=self;preview_row.add_child(height_ruler)
 var frame:=SubViewportContainer.new();frame.stretch=true;frame.custom_minimum_size=Vector2(300,180);frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL;preview_row.add_child(frame)
 preview=SubViewport.new();preview.own_world_3d=true;preview.size=Vector2i(400,250);frame.add_child(preview)
 world=Node3D.new();preview.add_child(world);world.add_child(preload("res://workshop_lighting.gd").environment(Color("29343b")))
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;world.add_child(camera);update_camera();frame.gui_input.connect(preview_input)
 timeline=preload("res://workshop_timeline.gd").new();preview_box.add_child(timeline);timeline.value_changed.connect(func(v):clock=v)
 editing_tools=preload("res://mob_graph_tools.gd").new();editing_tools.editor=self;add_child(editing_tools)
 inventory_tools=preload("res://mob_graph_inventory.gd").new();inventory_tools.editor=self;add_child(inventory_tools)
 timeline.model_edited.connect(editing_tools.timeline_edited);timeline.interaction_started.connect(func():playing=false)
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;dock.add_child(scroll)
 inspector=VBoxContainer.new();inspector.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(inspector)
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;root.add_child(status)
 encounter_tools=preload("res://mob_graph_behavior.gd").new();encounter_tools.editor=self;encounter_tools.encounter_only=true;add_child(encounter_tools)
 combat_fields=preload("res://mob_graph_behavior.gd").new();combat_fields.editor=self;add_child(combat_fields)
 body_fields=preload("res://mob_graph_behavior.gd").new();body_fields.editor=self;add_child(body_fields)
 rules_tools=preload("res://mob_graph_rules.gd").new();rules_tools.editor=self;add_child(rules_tools)
 behavior_tools=preload("res://mob_graph_behavior.gd").new();behavior_tools.editor=self;add_child(behavior_tools)
 live_preview=preload("res://mob_graph_live_preview.gd").new();live_preview.editor=self;add_child(live_preview)
 animation_previews=preload("res://mob_graph_animation_previews.gd").new();animation_previews.editor=self;add_child(animation_previews)
 animation_tools=preload("res://mob_graph_animations.gd").new();animation_tools.editor=self;add_child(animation_tools)
 animation_library=preload("res://mob_graph_animation_library.gd").new();animation_library.editor=self;add_child(animation_library)
 weapon_library=preload("res://mob_graph_weapon_library.gd").new();weapon_library.editor=self;add_child(weapon_library)
 flail_simulator=preload("res://mob_graph_flail_simulator.gd").new();flail_simulator.editor=self;add_child(flail_simulator)
 equipment_fitting=preload("res://mob_graph_equipment_fitting.gd").new();equipment_fitting.editor=self;add_child(equipment_fitting)
 characteristics_tools=preload("res://mob_graph_characteristics.gd").new();characteristics_tools.editor=self;add_child(characteristics_tools)
 identity_tools=preload("res://mob_graph_identity.gd").new();identity_tools.editor=self;add_child(identity_tools)
 refresh_timer=Timer.new();refresh_timer.one_shot=true;refresh_timer.wait_time=.18;add_child(refresh_timer);refresh_timer.timeout.connect(render_graph)
 var stored=JSON.parse_string(FileAccess.get_file_as_string(layout_path)) if FileAccess.file_exists(layout_path) else null
 if stored is Dictionary:positions=stored
 var result:Dictionary=await request({"op":"list"})
 if not result.is_empty():
  catalogs=result
  for item in catalogs.entries:projects.add_item(item.name);projects.set_item_metadata(projects.item_count-1,item.id)
 refresh_sources();status.text="Open a MOB or choose a model to begin."

func label(parent:Node,text:String,size:int=14):
 var l:=Label.new();l.text=text;l.add_theme_font_size_override("font_size",size);l.autowrap_mode=TextServer.AUTOWRAP_OFF if parent is HFlowContainer or parent is HBoxContainer else TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func button(parent:Node,text:String,callback:Callable):
 var b:=Button.new();b.text=text;parent.add_child(b);b.pressed.connect(callback);return b
func clear(parent:Node):
 for c in parent.get_children():parent.remove_child(c);c.queue_free()
func clone(value):return value.duplicate(true) if value is Dictionary or value is Array else value
func node_id(path:Array)->String:return "n"+JSON.stringify(path).sha256_text().left(20)
func value_at(path:Array):
 var value=document
 for key in path:
  if value is Dictionary:value=value.get(key)
  elif value is Array and int(key)<value.size():value=value[int(key)]
  else:return null
 return value
func has_path(path:Array)->bool:
 if path.is_empty():return true
 var parent=value_at(path.slice(0,-1))
 return parent.has(path[-1]) if parent is Dictionary else parent is Array and int(path[-1])<parent.size()
func write_path(path:Array,value,exists:bool=true):
 var parent=value_at(path.slice(0,-1))
 if parent is Dictionary:
  if exists:parent[path[-1]]=clone(value)
  else:parent.erase(path[-1])
 elif parent is Array:parent[int(path[-1])]=clone(value)
func edit_value(path:Array,value):
 if client.busy:return
 var old=clone(value_at(path));var exists:=has_path(path)
 if exists and old==value:return
 if not undo_stack.is_empty() and undo_stack[-1].path==path and undo_stack[-1].epoch==epoch:undo_stack[-1].after=clone(value)
 else:undo_stack.append({"path":path.duplicate(),"before":old,"after":clone(value),"exists":exists,"epoch":epoch})
 redo_stack.clear();write_path(path,value);dirty=true;status.text="Unsaved changes";refresh_timer.start()
func edit_transaction(changes:Array):
 if client.busy:return
 var entries:Array=[]
 for item in changes:
  if has_path(item.path) and value_at(item.path)==item.value:continue
  entries.append({"path":item.path.duplicate(),"before":clone(value_at(item.path)),"after":clone(item.value),"exists":has_path(item.path)})
 if entries.is_empty():return
 epoch+=1;undo_stack.append({"path":[],"epoch":epoch,"changes":entries});redo_stack.clear()
 for item in entries:write_path(item.path,item.after)
 dirty=true;status.text="Unsaved changes";refresh_timer.start()
func undo_edit(redo:bool):
 if client.busy:return
 var stack:Array=redo_stack if redo else undo_stack
 if stack.is_empty():return
 var change:Dictionary=stack.pop_back()
 if change.has("changes"):
  for item in change.changes:write_path(item.path,item.after if redo else item.before,true if redo else item.exists)
 else:write_path(change.path,change.after if redo else change.before,true if redo else change.exists)
 if redo:undo_stack.append(change)
 else:redo_stack.append(change)
 dirty=true;epoch+=1;render_graph();show_inspector(selected);live_preview.apply()

func request(operation:Dictionary)->Dictionary:
 if client.busy:status.text="An operation is already running.";return {}
 status.text="Working: "+str(operation.op)
 set_fields_editable(false)
 var response:Dictionary=await client.request(operation)
 set_fields_editable(true)
 if not response.get("ok",false):status.text=str(response.get("error","Operation failed"));return {}
 return response.result
func set_fields_editable(enabled:bool):
 for helper in [encounter_tools,combat_fields,body_fields]:
  if is_instance_valid(helper):helper.set_editable(enabled)
 if is_instance_valid(behavior_tools):behavior_tools.set_editable(enabled)
 if is_instance_valid(characteristics_tools):characteristics_tools.set_editable(enabled)
 if is_instance_valid(identity_tools):identity_tools.set_editable(enabled)
 if is_instance_valid(timeline):timeline.locked=not enabled;timeline.refresh()
 for control in controls.values():
  if not is_instance_valid(control):continue
  if control is BaseButton:control.disabled=not enabled
  elif control is LineEdit or control is SpinBox or control is TextEdit:control.editable=enabled
 if enabled and is_instance_valid(rules_tools):rules_tools.refresh()
func payload(op:String)->Dictionary:
 var draft:Dictionary=document.duplicate(true)
 if not draft.has("characteristicRules"):draft.characteristicRules={"modifiers":{},"thacoSource":"auto","savesSource":"auto"}
 draft.creature.combat.hpMode="fixed" if draft.get("templateType","mob")=="character" else "roll"
 return {"op":op,"id":mob_id,"revision":revision,"draft":draft,"fits":fits}
func accept(result:Dictionary):
 if not result.has("pack"):return
 if mob_id!=result.pack.id:
  store_positions();expanded.clear();visible_clips.clear();selected={}
  editing_tools.recipe={};editing_tools.sequence_dirty=false;editing_tools.sequence_owner="";editing_tools.fit_undo=[];editing_tools.fit_redo=[];editing_tools.assignment_path=[];editing_tools.sequence_editing=false
  for c in graph.get_children():
   if c is GraphNode:graph.remove_child(c);c.queue_free()
  nodes.clear()
 mob_id=result.pack.id;revision=result.revision;document=result.pack.draft;fits=result.get("fits",{});dirty=false;undo_stack.clear();redo_stack.clear();epoch+=1
 for i in projects.item_count:
  if projects.get_item_metadata(i)==mob_id:projects.select(i)
 render_graph();refresh_sources();show_inspector(selected);status.text="Opened "+str(document.name)
func open_project(id:String):
 if dirty:status.text="Save or reload before opening another MOB.";return
 var result:Dictionary=await request({"op":"open","id":id})
 if not result.is_empty():accept(result);fit_canvas.call_deferred();await build_preview()
func reload_project():
 if mob_id.is_empty():return
 var dialog:=ConfirmationDialog.new();dialog.dialog_text="Discard unsaved edits and reload the saved MOB?";add_child(dialog)
 dialog.confirmed.connect(func():dirty=false;open_project(mob_id);dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()
func save_project():
 if document.is_empty():return
 if editing_tools.sequence_dirty:
  await editing_tools.compose_sequence(false)
  if editing_tools.sequence_dirty:return
 var result:Dictionary=await request(payload("save"))
 if not result.is_empty():accept(result);status.text="Saved "+str(document.name)
func validate_project():
 if document.is_empty():return
 var result:Dictionary=await request(payload("inspect"))
 if result.is_empty():return
 clear(inspector);label(inspector,"Validation",20)
 for issue in result.get("issues",[]):label(inspector,str(issue))
 for limitation in result.get("limitations",[]):label(inspector,str(limitation))
 for row in result.get("review",[]):label(inspector,("✓ " if row.ok else "— ")+str(row.label))
 status.text="Validation complete."
func activate_project():
 if dirty:await save_project()
 if dirty or document.is_empty():return
 var result:Dictionary=await request({"op":"activate","id":mob_id})
 if result.has("build"):
  var loaded=preload("res://workshop_assets.gd").open_generation(result.build.manifest)
  if not loaded.is_empty():activated.emit(loaded.definition);status.text="Activated for new encounters."

func store_positions():
 if rebuilding or layout_pending or mob_id.is_empty():return
 var map:Dictionary=positions.get(mob_id,{})
 for id in nodes:
  var n=graph.get_node_or_null(NodePath(id))
  if n is GraphNode:map[id]=[n.position_offset.x,n.position_offset.y,n.size.x,n.size.y]
 positions[mob_id]=map
 var file=FileAccess.open(layout_path,FileAccess.WRITE)
 if file:file.store_string(JSON.stringify(positions))
func add_node(id:String,title:String,description:String,spec:Dictionary,position:Vector2,input:int=0,output:int=0):
 var n:=GraphNode.new();n.name=id;n.title=title;n.custom_minimum_size.x=230
 label(n,description);n.get_child(0).custom_minimum_size.x=210
 n.set_slot(0,input>=0,maxi(0,input),Color("d7b66b"),output>=0,maxi(0,output),Color("72c9e8"))
 var saved:Array=positions.get(mob_id,{}).get(id,[position.x,position.y]);n.position_offset=Vector2(saved[0],saved[1])
 graph.add_child(n);nodes[id]=spec
 n.dragged.connect(func(_a,_b):store_positions.call_deferred())
 if spec.get("expandable",false):button(n,"Collapse" if expanded.has(id) else "Expand",func():toggle_node(id))
 if not spec.get("identity",false) and not spec.get("characteristics",false) and not spec.get("behavior",false):button(n,"Properties",func():select_node(id))
func toggle_node(id:String):
 store_positions()
 if expanded.has(id):expanded.erase(id)
 else:expanded[id]=true
 render_graph()
func summary(value)->String:
 if value is Dictionary:return str(value.get("name",value.get("label",str(value.size())+" properties")))
 if value is Array:return str(value.size())+" entries"
 return str(value).left(90)
func render_graph():
 if not is_instance_valid(graph) or rebuilding:return
 if is_instance_valid(refresh_timer):refresh_timer.stop()
 store_positions();layout_pending=true;rebuilding=true;graph.clear_connections()
 for c in graph.get_children():
  if c is GraphNode:graph.remove_child(c);c.queue_free()
 nodes.clear()
 if document.is_empty():rebuilding=false;layout_pending=false;return
 add_node("mob",str(document.name),"",{"identity":true},Vector2(0,100),-1,0)
 identity_tools.populate(graph.get_node("mob"))
 var covered:Array=[]
 for i in GROUPS.size():
  var fields:Array=[]
  for field in GROUPS[i][1]:
   covered.append(field)
   if document.has(field):fields.append([field])
  if i<2:continue
  var id:="group_"+str(i);var pos:=Vector2(350+(i%3)*500,(i/3)*520)
  if i==6:
   add_node(id,"AI Behavior","",{"behavior":true,"fields":fields},pos)
   behavior_tools.populate(graph.get_node(NodePath(id)))
  elif i==2:
   add_node(id,"Animations","",{"animations":true,"fields":fields},pos)
   animation_tools.populate(graph.get_node(NodePath(id)))
  elif i==3:
   add_node(id,GROUPS[i][0],"",{"characteristics":true,"fields":fields},pos)
   characteristics_tools.populate(graph.get_node(NodePath(id)))
  elif i==4:
   add_node(id,"Equipment fitting","",{"behavior":true,"fields":fields},pos)
   button(graph.get_node(NodePath(id)),"Open Equipment Fitting",func():equipment_fitting.open())
  elif i==7:
   add_node(id,"Flail simulation","",{"behavior":true,"fields":fields},pos)
   button(graph.get_node(NodePath(id)),"Open Flail Simulator",func():flail_simulator.open())
  else:add_node(id,GROUPS[i][0],str(fields.size())+" sections",{"fields":fields,"expandable":true},pos)
  graph.connect_node("mob",0,id,0)
  if i not in [2,3,6] and expanded.has(id):
   for j in fields.size():branch(fields[j],id,Vector2(700,i*500+j*160),0)
 add_node("encounter_data","Encounter Data","",{"behavior":true,"fields":[["creature","encounter"]]},Vector2(1850,1040))
 encounter_tools.populate(graph.get_node("encounter_data"));graph.connect_node("mob",0,"encounter_data",0)
 var extras:Array=[]
 for key in document:
  if key not in covered and key not in ["moduleOrderVersion","step","characteristicRules","animationSetEquipment"]:extras.append([key])
 if not extras.is_empty():
  add_node("extensions","Other saved properties",str(extras.size())+" sections",{"fields":extras},Vector2(650,540));graph.connect_node("mob",0,"extensions",0)
 for clip_id in visible_clips:
  for i in document.clips.size():
   if document.clips[i].id==clip_id:add_clip_node(i)
 # Assignment references connect actual clip resources to their consumers.
 for id in nodes.keys():
  var path:Array=nodes[id].get("path",[])
  if path.size()==3 and path[0]=="assignments":
   var assignment=value_at(path)
   for i in document.clips.size():
    if document.clips[i].id==assignment.get("clipId",""):
     var clip_node:=add_clip_node(i);graph.connect_node(clip_node,0,id,0);break
 rebuilding=false
 finish_default_layout.call_deferred()
func finish_default_layout():
 var root_node=graph.get_node_or_null("mob")
 await get_tree().process_frame
 await get_tree().process_frame
 if not is_instance_valid(root_node) or root_node!=graph.get_node_or_null("mob"):return
 var saved:Dictionary=positions.get(mob_id,{})
 var fresh:=not saved.has("mob")
 for id in nodes:
  var node:GraphNode=graph.get_node(NodePath(id))
  var record:Array=saved.get(id,[])
  if record.size()>=4:node.size=Vector2(record[2],record[3])
  elif node.get_child_count()>0 and node.get_child(0) is ScrollContainer:
   var scroll:ScrollContainer=node.get_child(0)
   if scroll.get_child_count()>0:node.size.y=scroll.get_child(0).get_combined_minimum_size().y+50
 var defaults:Dictionary={"mob":Vector2.ZERO,"group_6":Vector2(480,0),"group_2":Vector2(1000,0),"group_4":Vector2(2400,0),"group_5":Vector2(2400,250),"group_7":Vector2(2400,500),"group_8":Vector2(2400,750),"extensions":Vector2(2400,1000)}
 defaults.encounter_data=Vector2(480,graph.get_node("group_6").size.y+40)
 defaults.group_3=defaults.encounter_data+Vector2(0,graph.get_node("encounter_data").size.y+40)
 for id in defaults:
  if nodes.has(id) and not saved.has(id):graph.get_node(NodePath(id)).position_offset=defaults[id]
 layout_pending=false
 store_positions()
 if fresh:fit_canvas()

func branch(path:Array,parent:String,position:Vector2,depth:int):
 if depth>6:return
 var value=value_at(path);var id:=node_id(path);var can_expand:bool=value is Dictionary or value is Array
 var input:=1 if path[0]=="assignments" and path.size()>=2 else 0
 var title:String=inventory_tools.node_title(path,value)
 add_node(id,title,summary(value),{"path":path,"expandable":can_expand and path[0] not in ["clips","flailPhysics","model"]},position,input,0)
 # Structural membership is a second input for animation consumers.
 var port:=0
 if input==1:graph.get_node(NodePath(id)).set_slot(1,true,0,Color("d7b66b"),false,0,Color.WHITE);port=1
 graph.connect_node(parent,0,id,port)
 if not expanded.has(id) or not can_expand or path[0] in ["clips","flailPhysics","model"]:return
 var keys:Array=value.keys() if value is Dictionary else range(value.size())
 var row:=0
 for key in keys:
  var child=value[key]
  if child is Dictionary or child is Array:
   branch(path+[key],id,position+Vector2(330,row*165),depth+1);row+=1
func add_clip_node(index:int)->String:
 var id:="clip_"+str(index)
 if nodes.has(id):return id
 var clip:Dictionary=document.clips[index]
 var row:=0
 for spec in nodes.values():
  if spec.has("clip"):row+=1
 add_node(id,clip.name,"%.2f seconds"%float(clip.duration),{"clip":index,"path":["clips",index]},Vector2(1400,row*150),-1,1)
 if clip.has("bowSequence"):
  var n:GraphNode=graph.get_node(NodePath(id))
  for part in ["notch","shoot"]:
   label(n,part.capitalize());var row_index:int=n.get_child_count()-1
   n.set_slot(row_index,true,1,Color("72c9e8"),false,0,Color.WHITE)
   for i in document.clips.size():
    if document.clips[i].id==clip.bowSequence[part].clipId and i!=index:
     var source_id:=add_clip_node(i);graph.connect_node(source_id,0,id,0 if part=="notch" else 1);break
 return id
func select_node(id:StringName):
 if rebuilding or not nodes.has(str(id)):return
 epoch+=1;selected=nodes[str(id)];show_inspector(selected)
 var path:Array=selected.get("path",[])
 if path.size()==3 and path[0]=="assignments":play_assignment(value_at(path))
func fit_canvas():
 if nodes.is_empty():return
 var bounds:=Rect2();var first:=true
 for id in nodes:
  var n:GraphNode=graph.get_node(NodePath(id));var rect:=Rect2(n.position_offset,n.size.max(n.get_combined_minimum_size()).max(Vector2(240,120)))
  bounds=rect if first else bounds.merge(rect);first=false
 graph.zoom=clampf(minf((graph.size.x-70)/bounds.size.x,(graph.size.y-80)/bounds.size.y),graph.zoom_min,1.0)
 graph.scroll_offset=bounds.get_center()*graph.zoom-graph.size*.5
func find_node(text:String):
 for id in nodes:
  var n:GraphNode=graph.get_node(NodePath(id))
  if n.title.to_lower().contains(text.to_lower()):graph.zoom=1;graph.scroll_offset=n.position_offset-graph.size*.5+n.size*.5;select_node(id);return
 status.text="No visible node matches. Expand its parent or add the source clip."

func show_inspector(spec:Dictionary):
 if is_instance_valid(equipment_fitting) and equipment_fitting.visible:return
 clear(inspector);controls.clear()
 editing_tools.fit_enabled=false
 if document.is_empty():label(inspector,"Node properties",20);return
 label(inspector,"Node properties",20)
 if spec.get("animations",false) or spec.get("identity",false) or spec.get("characteristics",false) or spec.get("behavior",false):return
 if inventory_tools.handles(spec):inventory_tools.show(spec);return
 if spec.has("clip"):
  var clip:Dictionary=document.clips[spec.clip];label(inspector,clip.name);label(inspector,"%.3f seconds"%float(clip.duration));button(inspector,"Play clip",func():play_clip(spec.clip));editing_tools.show_animation(spec.clip,[]);return
 if spec.has("fields"):
  for path in spec.fields:property_group(path)
 elif spec.has("path"):
  property_group(spec.path)
  var path:Array=spec.path
  if path.size()==3 and path[0]=="assignments":editing_tools.show_assignment(path)
  if path.size()>1 and path[0] not in ["clips","model","flailPhysics"] and value_at(path.slice(0,-1)) is Array:
   button(inspector,"Delete node…",func():confirm_delete(path))
 else:label(inspector,"Select a node on the canvas.")
func property_group(path:Array):
 var value=value_at(path)
 label(inspector,str(path[-1]).capitalize(),17)
 if "fitsByItem" in path:label(inspector,"Stored item fits are retained. Select an equipped item's Fit control to edit its active fit.");return
 if "grips" in path:
  if path.size()>2 and fits.has(path[2]):show_fit(path[2])
  else:
   for slot in fits:button(inspector,"Fit "+slot,func():show_fit(slot))
  return
 if path[0] in ["clips","flailPhysics","model","publishedSource","capabilities"]:
  label(inspector,summary(value))
  if path[0]=="clips":button(inspector,"Shared / Kevin library",browse_library)
  if path[0]=="flailPhysics":button(inspector,"Rebuild physics bakes",bake_flail)
  return
 if value is Dictionary:
  for field in value:
   if field in ["data","frames","fitsByItem","grips"]:continue
   if value[field] is Dictionary or value[field] is Array:property_link(path+[field])
   else:field_control(path+[field],value[field])
  if path==["equipment"]:
   for slot in fits:button(inspector,"Fit "+slot,func():show_fit(slot))
 elif value is Array:
  if path[-1]=="items":button(inspector,"Add loadout item",func():
   var items:Array=value.duplicate(true);items.append({"id":catalogs.items[0].id,"quantity":1,"location":"back"});epoch+=1;edit_value(path,items);reveal(path+[items.size()-1]))
  for i in value.size():
   if value[i] is Dictionary or value[i] is Array:property_link(path+[i])
   else:field_control(path+[i],value[i])
 else:field_control(path,value)
func confirm_delete(path:Array):
 if client.busy:return
 var dialog:=ConfirmationDialog.new();dialog.dialog_text="Delete this configuration node? This can be undone before saving.";add_child(dialog)
 dialog.confirmed.connect(func():
  var parent:Array=path.slice(0,-1);var rows:Array=clone(value_at(parent));rows.remove_at(int(path[-1]));epoch+=1;edit_value(parent,rows);selected={"path":parent};render_graph();show_inspector(selected);dialog.queue_free())
 dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()
func property_link(path:Array):
 button(inspector,str(path[-1]).capitalize()+" · "+summary(value_at(path)),func():selected={"path":path};epoch+=1;show_inspector(selected))
func options_for(path:Array)->Array:
 var key=str(path[-1]);var options:Array=[]
 if path==["raceId"]:for entry in catalogs.races:options.append([entry.id,entry.label])
 elif path==["gender"]:options=catalogs.genders
 elif path.size()==2 and path[0]=="equipment" and key in ["main","off","shield","back"]:
  options=[["none","None"]]
  var collection:String={"main":"weapons","off":"offWeapons","shield":"shields","back":"back"}[key]
  for entry in catalogs[collection]:options.append([entry.id,entry.get("label",entry.id)])
 elif key=="clipId":for clip in document.clips:options.append([clip.id,clip.name])
 elif key=="id" and "spells" in path:for item in catalogs.spells:options.append([item.id,item.name])
 elif key=="id" and ("inventoryItems" in path or "items" in path):for item in catalogs.items:options.append([item.id,item.name])
 elif key=="id" and "classes" in path:options=catalogs.classes
 elif key=="location":options=[["main-hand","Right hand"],["off-hand","Left hand"],["back","Back"],["inventory","Inventory"]]
 elif key=="mode" and path[0]=="assignments":options=["animation","pose"]
 elif path==["modelUpAxis"]:options=["Y","Z"]
 else:
  var fields=JSON.parse_string(FileAccess.get_file_as_string("res://workshop_fields.json"))
  for group in fields:
   for field in fields[group]:
    if path.size()==3 and path[0]=="creature" and field[0]==str(path[1])+"."+key and field.size()>2 and field[2] is Array:options=field[2]
 return options
func field_control(path:Array,value):
 label(inspector,str(path[-1]).capitalize())
 var options:Array=options_for(path);var c:Control
 if not options.is_empty():
  var pick:=OptionButton.new();c=pick
  for option in options:
   var v=option[0] if option is Array else option;var title=option[1] if option is Array else option
   pick.add_item(str(title));pick.set_item_metadata(pick.item_count-1,v)
   if v==value:pick.select(pick.item_count-1)
  pick.item_selected.connect(func(i):
   if path.size()==2 and path[0]=="equipment" and path[1] in ["main","off","shield","back"]:equip(path[1],pick.get_item_metadata(i))
   elif path.size()==3 and path[0]=="inventoryItems" and path[-1]=="location":
    var allowed=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"inventory-location","items":document.inventoryItems,"index":path[1],"location":pick.get_item_metadata(i)})))
    if allowed:edit_value(path,pick.get_item_metadata(i))
    else:status.text="That hand is already occupied.";show_inspector.call_deferred(selected)
   else:edit_value(path,pick.get_item_metadata(i)))
 elif value is bool:
  var check:=CheckBox.new();c=check;check.button_pressed=value;check.toggled.connect(func(v):edit_value(path,v))
 elif value is float or value is int:
  var spin:=SpinBox.new();c=spin;spin.min_value=-1000000;spin.max_value=1000000;spin.step=.001;spin.value=value;spin.value_changed.connect(func(v):edit_value(path,v))
 elif value==null:
  var optional:=LineEdit.new();c=optional;optional.placeholder_text="Inherited / unset";optional.text_changed.connect(func(v):if v.is_empty() or v.is_valid_float():edit_value(path,null if v.is_empty() else float(v)))
 else:
  var text:=LineEdit.new();c=text;text.text=str(value);text.text_changed.connect(func(v):edit_value(path,v))
 c.size_flags_horizontal=Control.SIZE_EXPAND_FILL;inspector.add_child(c);controls[JSON.stringify(path)]=c
 set_fields_editable(not client.busy)

func add_record(kind:int):
 if document.is_empty() or client.busy:return
 if kind==0:inventory_tools.show({"path":["inventoryItems"]});return
 if kind==1:inventory_tools.add_loadout();return
 if kind==2:characteristics_tools.add_class("fighter");find_node("Characteristics");return
 var path:Array;var entry:Dictionary
 match kind:
  0:path=["inventoryItems"];entry={"id":catalogs.items[0].id,"quantity":1,"location":"inventory"}
  1:
   if not document.has("weaponLoadouts"):edit_value(["weaponLoadouts"],{"enabled":false,"options":[]});epoch+=1
   path=["weaponLoadouts","options"];entry={"label":"New loadout","weight":0,"items":[]}
  2:path=["classes"];entry={"id":"fighter","level":1}
  3:path=["creature","spells"];entry={"id":catalogs.spells[0].id,"kind":"learned","level":1,"uses":1,"notes":""}
  4:path=["creature","attacks"];entry={"name":"Claw","count":1,"damageSM":"1d4","damageL":"1d4","type":"S","target":"same","animation":"claw"}
  5:path=["creature","traits"];entry={"kind":"custom","name":"New trait","amount":0,"delay":0,"exceptions":"","description":""}
  _:
   clear(inspector);label(inspector,"Add animation action",20)
   for slot in catalogs.slots:button(inspector,slot[1],func():edit_value(["assignments",slot[0]],document.assignments.get(slot[0],[]));reveal(["assignments",slot[0]]))
   return
 var rows:Array=clone(value_at(path));rows.append(entry);epoch+=1;edit_value(path,rows);reveal(path+[rows.size()-1])
func reveal(path:Array):
 if path[0]=="creature":
  var id:="group_6";var title:="AI Behavior"
  if path.size()>1:
   if path[1]=="encounter":id="encounter_data";title="Encounter Data"
   elif path[1]=="combat":id="group_3";title="Characteristics"
   elif path[1]=="body":id="mob";title=str(document.name)
  render_graph();select_node(id);find_node(title);return
 if path[0] in ["stats","classes"]:
  render_graph();select_node("group_3");find_node("Characteristics");return
 for i in GROUPS.size():
  if path[0] in GROUPS[i][1]:expanded["group_"+str(i)]=true
 for length in range(1,path.size()):expanded[node_id(path.slice(0,length))]=true
 render_graph();selected={"path":path};show_inspector(selected)
 var id:=node_id(path)
 if nodes.has(id):graph.zoom=1;graph.scroll_offset=graph.get_node(NodePath(id)).position_offset-graph.size*.5
func connect_nodes(from:StringName,from_port:int,to:StringName,to_port:int):
 if client.busy or from_port!=0:return
 var source:Dictionary=nodes.get(str(from),{});var target:Dictionary=nodes.get(str(to),{});var path:Array=target.get("path",[])
 if source.has("clip") and target.has("clip") and document.clips[target.clip].has("bowSequence"):
  var source_clip:Dictionary=document.clips[source.clip]
  if source_clip.has("bowSequence") or to_port>1:status.text="Choose a source animation for Notch or Shoot.";return
  var recipe:Dictionary=document.clips[target.clip].bowSequence.duplicate(true)
  recipe["notch" if to_port==0 else "shoot"]={"clipId":source_clip.id,"start":0,"end":source_clip.duration,"speed":1}
  editing_tools.show_sequence(recipe,document.clips[target.clip].id);editing_tools.mark_sequence_dirty();return
 if to_port!=0:return
 if not source.has("clip") or path.size()<2 or path[0]!="assignments":status.text="Edit membership in the node inspector.";return
 var clip:Dictionary=document.clips[source.clip]
 var assignment:Dictionary={"clipId":clip.id,"start":0.0,"end":clip.duration,"speed":1.0,"loop":path[1]!="death","mode":"animation"}
 if path[1]=="bow":assignment.bowTiming={"draw":clip.duration*.25,"release":clip.duration*.65}
 epoch+=1
 if path.size()==3:edit_value(path,assignment)
 else:
  var rows:Array=document.assignments.get(path[1],[]).duplicate(true) if path[1]=="death" else []
  rows.append(assignment);edit_value(path,rows)
 render_graph();status.text="Animation connected."

func refresh_sources():
 sources.clear();source_rows.clear()
 for model in catalogs.get("models",[]):sources.add_item("Model · "+str(model.label));source_rows.append({"model":model.id})
 for i in document.get("clips",[]).size():sources.add_item(document.clips[i].name);source_rows.append({"clip":i})
func add_source():
 if client.busy or sources.selected<0:return
 var source:Dictionary=source_rows[sources.selected]
 if source.has("clip"):
  visible_clips[document.clips[source.clip].id]=true;render_graph();select_node("clip_"+str(source.clip));find_node(document.clips[source.clip].name);return
 if dirty:status.text="Save or reload before starting another model.";return
 var result:Dictionary=await request({"op":"repository-model","modelId":source.model,"id":"graph-mob-"+str(Time.get_unix_time_from_system()).replace(".","-"),"replace":false})
 if not result.is_empty():accept(result);fit_canvas.call_deferred();await build_preview()
func browse_library():
 await animation_library.open()
func import_library(source:String,key:String,show_node:bool=true)->String:
 var operation:=payload("library-animation");operation.source=source;operation.keys=[key];operation.incrementalPreview=is_instance_valid(actor) and actor.flails.is_empty();operation.previewHandPose=hand_pose
 var result:Dictionary=await request(operation)
 if result.is_empty() or not result.has("selectedClipId"):return ""
 accept(result)
 var installed:=false
 if result.get("previewClip")!=null and is_instance_valid(actor):installed=await preload("res://workshop_clip_install.gd").install(actor,result.previewClip,document,get_tree())
 if not installed:await build_preview()
 if show_node:visible_clips[result.selectedClipId]=true
 render_graph()
 for i in document.clips.size():
  if document.clips[i].id==result.selectedClipId:play_clip(i);break
 status.text="Imported animation."
 return str(result.selectedClipId)
func equip(slot:String,item:String):
 var operation:=payload("equipment");operation.slot=slot;operation.item=item
 var result:Dictionary=await request(operation)
 if not result.is_empty():accept(result);await build_preview()
func show_fit(slot:String):
 equipment_fitting.open(slot)
func bake_flail():
 var result:Dictionary=await request(payload("flail-bake"))
 if result.has("physics"):epoch+=1;edit_value(["flailPhysics"],result.physics);status.text="Physics bakes ready; save to retain."
func choose_file(op:String):
 if client.busy:return
 if dirty and op=="import":status.text="Save or reload before importing.";return
 var dialog:=FileDialog.new();dialog.use_native_dialog=true;dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.filters=PackedStringArray(["*.zip ; MOB project"]);dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if op=="export" else FileDialog.FILE_MODE_OPEN_FILE;add_child(dialog)
 dialog.file_selected.connect(func(file):archive_operation(op,file);dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.7)
func archive_operation(op:String,file:String):
 if op=="export":
  if dirty:await save_project()
  if dirty:return
  var result:Dictionary=await request({"op":"export","id":mob_id,"file":file})
  if not result.is_empty():status.text="Exported "+file
 else:
  var info:Dictionary=await request({"op":"import-info","file":file})
  if info.is_empty():return
  if info.get("exists",false):
   var dialog:=ConfirmationDialog.new();dialog.dialog_text="Replace the saved MOB with this archive? Previous revisions are retained.";add_child(dialog)
   dialog.confirmed.connect(func():replace_archive(info.id,file);dialog.queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered();return
  var result:Dictionary=await request({"op":"import","id":info.id,"file":file})
  if not result.is_empty():accept(result);await build_preview()
func replace_archive(id:String,file:String):
 var result:Dictionary=await request({"op":"import","id":id,"file":file,"replace":true})
 if not result.is_empty():accept(result);await build_preview()

func build_preview():
 var build_start:=Time.get_ticks_msec()
 if document.is_empty():return
 var result:Dictionary=await request(payload("preview"))
 if not result.has("build"):return
 var converted_at:=Time.get_ticks_msec()
 var loaded=preload("res://workshop_assets.gd").open_generation(result.build.manifest)
 if loaded.is_empty():status.text="Preview failed asset validation.";return
 if is_instance_valid(actor):actor.free()
 actor=preload("res://actor.gd").new();world.add_child(actor);actor.setup(loaded.scene,loaded.definition,0);actor.paused=true;actor.workshop_preview=true
 animation_previews.set_source(loaded.scene,loaded.definition)
 hand_pose=document.equipment.get("primaryHandPose",{}).duplicate(true)
 preload("res://workshop_lighting.gd").apply(actor.model);editing_tools.capture_preview();live_preview.capture();frame_actor()
 print("GRAPH_PREVIEW_TIMING conversion_ms=",converted_at-build_start," setup_ms=",Time.get_ticks_msec()-converted_at)
 if document.assignments.get("idle",[]).size()>0:play_assignment(document.assignments.idle[0])
 status.text="Preview updated."
func play_clip(index:int):
 editing_tools.assignment_path=[];editing_tools.sequence_editing=false
 var clip:Dictionary=document.clips[index];play_assignment({"clipId":clip.id,"start":0.0,"end":clip.duration,"speed":1.0,"loop":true})
func play_assignment(assignment:Dictionary):
 if not is_instance_valid(actor):return
 var index:=-1
 for i in document.clips.size():
  if document.clips[i].id==assignment.get("clipId",""):index=i;break
 action="clip__"+str(index)
 if not actor.definition.assignments.has(action):status.text="Update preview to include this animation.";return
 actor.definition=actor.definition.duplicate();actor.definition.assignments=actor.definition.assignments.duplicate()
 var a:Dictionary=actor.definition.assignments[action].duplicate(true)
 for key in ["start","end","speed","loop","mode","bowTiming"]:
  if assignment.has(key):a[key]=assignment[key]
 actor.definition.assignments[action]=a;actor.player.stop();actor.skeleton.reset_bone_poses();actor.set_action(action)
 editing_tools.preview_assignment=assignment.duplicate(true)
 if not editing_tools.sequence_editing:editing_tools.range_fields=assignment.duplicate(true)
 editing_tools.set_clip_timeline(document.clips[index],assignment)
 clock=0;timeline.max_value=maxf(.001,(float(a.end)-float(a.start))/maxf(.001,float(a.get("speed",1))));playing=a.get("mode","")!="pose"
func _process(delta:float):
 if is_instance_valid(height_ruler):height_ruler.queue_redraw()
 if not is_instance_valid(actor):return
 if playing:
  var a:Dictionary=actor.definition.assignments.get(action,{})
  clock=fposmod(clock+delta,maxf(.001,timeline.max_value)) if a.get("loop",true) else minf(clock+delta,timeline.max_value)
  timeline.set_value_no_signal(clock)
 editing_tools.before_sample()
 actor.clock=clock;actor.sample();editing_tools.after_sample()
 timeline.refresh()
func frame_actor():
 if document.is_empty():return
 camera_focus=null;camera_zoom=maxf(1.0,float(document.get("height",6.0))*.4921259843*1.5);update_camera()
func update_camera():
 camera.size=camera_zoom;var target:Vector3=camera_focus if camera_focus is Vector3 else Vector3(0,camera_zoom*.3,0);camera.position=target+Vector3(sin(orbit)*cos(elevation),sin(elevation),cos(orbit)*cos(elevation))*10;camera.look_at(target)
func preview_input(event:InputEvent):
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
  var target:Vector3=camera_focus if camera_focus is Vector3 else Vector3(0,camera_zoom*.3,0)
  var units:float=camera.size/maxf(1,preview.size.y)
  camera_focus=target-camera.global_basis.x*event.relative.x*units+camera.global_basis.y*event.relative.y*units;update_camera();return
 if editing_tools.fit_input(event):return
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:orbit-=event.relative.x*.01;elevation=clampf(elevation+event.relative.y*.01,-.2,1.4);update_camera()
 if event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_WHEEL_UP:camera_zoom=maxf(.15,camera_zoom*.9)
  elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:camera_zoom=minf(30,camera_zoom/ .9)
  update_camera()
func leave():
 if client.busy:status.text="Wait for the current save/import to finish.";return
 if dirty:
  var dialog:=ConfirmationDialog.new();dialog.dialog_text="Discard unsaved graph edits?";add_child(dialog);dialog.confirmed.connect(func():store_positions();closed.emit();queue_free());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()
 else:store_positions();closed.emit();queue_free()
