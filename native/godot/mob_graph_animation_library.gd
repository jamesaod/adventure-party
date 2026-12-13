extends PanelContainer
var editor:Control
var source:OptionButton
var section:OptionButton
var sex:OptionButton
var attack:OptionButton
var movement:OptionButton
var search:LineEdit
var rows:VBoxContainer
var page_label:Label
var page:=0
var entries:Array=[]
var filtered:Array=[]
var importing:=false
var resolved:Dictionary={}
const PAGE_SIZE=12
func _ready():
 position=Vector2(25,105);custom_minimum_size=Vector2(310,260);size=Vector2(320,minf(340,get_viewport_rect().size.y-125))
 theme=editor.theme.duplicate();theme.default_font_size=9
 for type in ["VBoxContainer","HBoxContainer"]:theme.set_constant("separation",type,1)
 for type in ["Button","OptionButton","LineEdit"]:
  for state in ["normal","hover","pressed","disabled","focus"]:
   var compact:StyleBoxFlat=editor.theme.get_stylebox("normal",type).duplicate()
   compact.content_margin_left=3;compact.content_margin_right=3;compact.content_margin_top=1;compact.content_margin_bottom=1;compact.set_corner_radius_all(2)
   if state=="hover":compact.bg_color=Color("23435b")
   theme.set_stylebox(state,type,compact)
 var style:=StyleBoxFlat.new();style.bg_color=Color("10283f");style.border_color=Color("bfa66b");style.set_border_width_all(2)
 for side in ["left","right","top","bottom"]:style.set("content_margin_"+side,4)
 add_theme_stylebox_override("panel",style)
 var body:=VBoxContainer.new();add_child(body)
 var header:=HBoxContainer.new();body.add_child(header)
 var title:=Label.new();title.text="Animation Library";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.mouse_filter=Control.MOUSE_FILTER_STOP;header.add_child(title)
 title.gui_input.connect(func(event):
  if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:position+=event.relative)
 editor.button(header,"Close",hide)
 var filters:=HBoxContainer.new();body.add_child(filters)
 source=OptionButton.new();filters.add_child(source)
 for name in ["Current unit","Kevin's Library","Shared library"]:source.add_item(name)
 section=OptionButton.new();filters.add_child(section)
 section.add_item("Main animations");section.add_item("Optional movement")
 var choices:=HBoxContainer.new();body.add_child(choices)
 sex=OptionButton.new();choices.add_child(sex)
 for item in [["","Male / Female"],["M","Male"],["F","Female"],["unspecified","Unspecified"]]:
  sex.add_item(item[1]);sex.set_item_metadata(sex.item_count-1,item[0])
 attack=OptionButton.new();attack.size_flags_horizontal=Control.SIZE_EXPAND_FILL;choices.add_child(attack);attack.add_item("All weapon / attack types");attack.set_item_metadata(0,"")
 var options:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"filters"})))
 for item in options.attacks:attack.add_item(item[1]);attack.set_item_metadata(attack.item_count-1,item[0])
 movement=OptionButton.new();body.add_child(movement);movement.add_item("All animation types");movement.set_item_metadata(0,"")
 for item in options.movements:movement.add_item(item[1]);movement.set_item_metadata(movement.item_count-1,item[0])
 movement.item_selected.connect(func(_v):refresh())
 sex.item_selected.connect(func(_v):refresh());attack.item_selected.connect(func(_v):refresh())
 search=LineEdit.new();search.placeholder_text="Search animations";body.add_child(search)
 source.item_selected.connect(func(_v):refresh());section.item_selected.connect(func(_v):refresh());search.text_changed.connect(func(_v):refresh())
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(scroll)
 rows=VBoxContainer.new();rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(rows)
 var navigation:=HBoxContainer.new();body.add_child(navigation)
 editor.button(navigation,"Previous",func():page=maxi(0,page-1);render_page())
 page_label=Label.new();page_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;navigation.add_child(page_label)
 editor.button(navigation,"Next",func():page=mini(maxi(0,(filtered.size()-1)/PAGE_SIZE),page+1);render_page())
 hide()
static func optional_movement(title:String)->bool:
 var name:=title.to_lower().replace(" ","").replace("_","").replace("-","")
 if name.contains("[rm]"):return true
 var locomotion:=name.contains("walk") or name.contains("run") or name.contains("jog") or name.contains("sprint") or name.contains("strafe")
 return locomotion and (name.contains("strafe") or name.contains("backward") or name.contains("backpedal") or name.contains("left") or name.contains("right"))
func open():
 show();move_to_front()
 if editor.library.is_empty():editor.library=await editor.request({"op":"animation-catalog"})
 refresh()
func refresh():
 entries.clear();page=0
 var kind:String=["current","kevin","shared"][source.selected]
 var clips:Array=editor.document.get("clips",[]) if kind=="current" else editor.library.get(kind,[])
 var metadata:Array=[]
 for clip in clips:
  var entry:Dictionary={}
  for key in ["name","label","displayName","sourceAnimation","sex","sourceVariant","attackType"]:
   if clip.has(key):entry[key]=clip[key]
  metadata.append(entry)
 var classifications:Array=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"animation-metadata","clips":metadata})))
 for i in clips.size():
  var clip:Dictionary=clips[i]
  var title:String=str(clip.get("displayName",clip.get("label",clip.get("name","Clip"))))
  if kind=="kevin":title+=" · "+str(clip.get("pack",""))+" "+str(clip.get("sex",""))
  entries.append({"type":"mob-animation","source":kind,"key":str(clip.get("sourceKey",clip.get("file",""))),"clipId":str(clip.get("id","")),"mobId":editor.mob_id,"title":title,"sex":classifications[i].sex,"attackType":classifications[i].attackType,"movementType":classifications[i].movementType})
 filtered=entries.filter(func(entry):return optional_movement(entry.title)==(section.selected==1) and (str(sex.get_selected_metadata()).is_empty() or entry.sex==sex.get_selected_metadata()) and (str(attack.get_selected_metadata()).is_empty() or entry.attackType==attack.get_selected_metadata()) and (str(movement.get_selected_metadata()).is_empty() or (movement.get_selected_metadata()=="movement" and entry.movementType in ["walk","jog","run","sprint"]) or entry.movementType==movement.get_selected_metadata()) and (search.text.is_empty() or entry.title.to_lower().contains(search.text.to_lower())))
 render_page()
func render_page():
 editor.clear(rows)
 for i in range(page*PAGE_SIZE,mini(filtered.size(),(page+1)*PAGE_SIZE)):
  var row=preload("res://mob_graph_library_row.gd").new();row.text=filtered[i].title;row.clip_data=filtered[i];row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;row.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;rows.add_child(row)
  var text_width:float=row.get_theme_font("font").get_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x
  row.custom_minimum_size=Vector2(minf(300,text_width+8),0)
  row.pressed.connect(func():preview_clip(row.clip_data))
 page_label.text="%d / %d · %d clips"%[page+1,maxi(1,ceili(float(filtered.size())/PAGE_SIZE)),filtered.size()]
func can_drop(data:Variant)->bool:
 return not importing and not editor.client.busy and data is Dictionary and data.get("type")=="mob-animation" and data.get("mobId")==editor.mob_id and not editor.mob_id.is_empty()
func resolve_clip(data:Dictionary)->String:
 if data.source=="current":return str(data.clipId)
 var cache_key:String=editor.mob_id+":"+data.source+":"+data.key
 if resolved.has(cache_key):
  for clip in editor.document.clips:
   if clip.id==resolved[cache_key]:return str(clip.id)
 var undo:Array=editor.undo_stack.duplicate(true);var redo:Array=editor.redo_stack.duplicate(true)
 var id:String=await editor.import_library(data.source,data.key,false)
 editor.undo_stack=undo;editor.redo_stack=redo
 if not id.is_empty():resolved[cache_key]=id
 return id
func preview_clip(data:Dictionary):
 if not can_drop(data):return
 importing=true
 var id:String=await resolve_clip(data)
 for i in editor.document.clips.size():
  if editor.document.clips[i].id==id:editor.play_clip(i);break
 importing=false
func assign(key:String,data:Dictionary):
 if not can_drop(data):return
 importing=true
 var id:String=await resolve_clip(data)
 var clip:Dictionary={}
 for entry in editor.document.clips:
  if entry.id==id:clip=entry;break
 if not clip.is_empty():
  var assignment:Dictionary={"clipId":id,"start":0,"end":clip.duration,"speed":1,"loop":key.ends_with("-hold") if preload("res://mob_graph_animations.gd").is_reaction(key) else key!="death","mode":"animation"}
  if key=="bow":assignment.bowTiming={"draw":float(clip.duration)*.25,"release":float(clip.duration)*.65}
  var assignments:Array=editor.document.assignments.get(key,[]).duplicate(true) if key=="death" or preload("res://mob_graph_animations.gd").is_reaction(key) else []
  assignments.append(assignment);editor.epoch+=1;editor.edit_value(["assignments",key],assignments);editor.render_graph();editor.play_assignment(assignment)
  editor.status.text="Assigned "+str(clip.name)+" · "+key
 importing=false
