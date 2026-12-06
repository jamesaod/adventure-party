extends PanelContainer
var editor:Control
var search:LineEdit
var rows:VBoxContainer
var prepared:Dictionary={}
var failed:Dictionary={}
var working:=false
var targets:Dictionary={}
func _ready():
 position=Vector2(350,105);custom_minimum_size=Vector2(220,200);size=Vector2(235,360);theme=editor.animation_library.theme
 var style:=StyleBoxFlat.new();style.bg_color=Color("10283f");style.border_color=Color("bfa66b");style.set_border_width_all(2)
 for side in ["left","right","top","bottom"]:style.set("content_margin_"+side,4)
 add_theme_stylebox_override("panel",style)
 var body:=VBoxContainer.new();add_child(body);var header:=HBoxContainer.new();body.add_child(header)
 var title:=Label.new();title.text="1.0 Weapon Library";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.mouse_filter=Control.MOUSE_FILTER_STOP;header.add_child(title)
 title.gui_input.connect(func(event):
  if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:position+=event.relative)
 editor.button(header,"Close",hide)
 search=LineEdit.new();search.placeholder_text="Search weapons";body.add_child(search);search.text_changed.connect(func(_v):refresh())
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(scroll)
 rows=VBoxContainer.new();rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(rows);hide()
func open():show();move_to_front();refresh()
func refresh():
 editor.clear(rows)
 var items:Array=[{"id":"none","label":"Empty slot","kind":"empty"}]+editor.catalogs.get("weaponLibrary",[])
 for item in items:
  if not search.text.is_empty() and not str(item.label).to_lower().contains(search.text.to_lower()):continue
  var row=preload("res://mob_graph_library_row.gd").new();row.text=item.label;row.clip_data={"type":"mob-weapon","id":item.id,"kind":item.kind};row.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;rows.add_child(row)
func item(id:String)->Dictionary:
 for entry in editor.catalogs.get("weaponLibrary",[]):
  if entry.id==id:return entry
 return {}
func label_for(id:String)->String:
 if id=="none":return "—"
 return str(item(id).get("label",id))
func selection(set_id:String)->Dictionary:return editor.document.get("animationSetEquipment",{}).get(set_id,{})
func key_for(set_id:String,chosen:Dictionary)->String:
 return JSON.stringify([editor.mob_id,set_id if chosen.values().has("flail") else "",editor.document.get("model"),editor.document.get("height"),editor.document.get("equipment"),editor.fits,chosen,editor.document.get("flailPhysics",{}).get("tuning",{}) if chosen.values().has("flail") else {},editor.document.assignments if chosen.values().has("flail") else {}])
func ready_equipment(set_id:String)->Dictionary:return prepared.get(key_for(set_id,selection(set_id)),{})
func ensure(set_id:String):
 var chosen:=selection(set_id);var key:=key_for(set_id,chosen)
 if chosen.is_empty() or prepared.has(key) or failed.has(key) or working or editor.client.busy:return
 await prepare(set_id,chosen)
func prepare(set_id:String,chosen:Dictionary)->Dictionary:
 var key:=key_for(set_id,chosen)
 if prepared.has(key):return prepared[key]
 working=true
 var operation:Dictionary=editor.payload("set-equipment");operation.setId=set_id;operation.selection=chosen
 var result:Dictionary=await editor.request(operation)
 if result.has("equipment"):prepared[key]=result
 else:failed[key]=true
 working=false;return result
func can_drop(data:Variant)->bool:
 return not working and not editor.client.busy and not editor.mob_id.is_empty() and data is Dictionary and data.get("type")=="mob-weapon" and (data.get("id")=="none" or not item(str(data.get("id",""))).is_empty())
func assign(set_id:String,data:Dictionary,slot:String="auto"):
 if not can_drop(data):return
 if slot=="auto":slot="shield" if data.kind=="shield" else "main"
 var entry:=item(data.id)
 if data.id!="none" and ((slot=="shield" and data.kind!="shield") or (slot!="shield" and data.kind!="weapon") or (slot=="off" and not entry.get("off",false))):
  editor.status.text="That item cannot use this slot.";return
 var chosen:Dictionary=selection(set_id).duplicate(true)
 if chosen.is_empty():
  for hand in ["main","off","shield"]:chosen[hand]=editor.document.get("equipment",{}).get(hand,"none")
 chosen[slot]=data.id
 if slot=="main" and (entry.get("hands",1)==2 or entry.get("left",false)):chosen.off="none";chosen.shield="none"
 elif slot in ["off","shield"] and data.id!="none":
  var main:=item(chosen.main)
  if main.get("hands",1)==2 or main.get("left",false):editor.status.text="The main weapon occupies both hands.";return
  chosen["off" if slot=="shield" else "shield"]="none"
 var result:Dictionary=await prepare(set_id,chosen)
 if not result.has("equipment"):return
 var sets:Dictionary=editor.document.get("animationSetEquipment",{}).duplicate(true);sets[set_id]=chosen
 editor.epoch+=1;editor.edit_value(["animationSetEquipment"],sets);editor.render_graph();editor.status.text="Updated "+set_id+" preview equipment."
func add_targets(parent:Control,set_id:String):
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",2);parent.add_child(row);targets[set_id]={}
 var chosen:=selection(set_id)
 if chosen.is_empty():chosen=editor.document.get("equipment",{})
 for slot in ["main","off","shield"]:
  var button:=Button.new();button.text=("Weapon" if slot=="main" else slot.capitalize())+": "+label_for(str(chosen.get(slot,"none")));button.add_theme_font_size_override("font_size",9);button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;button.custom_minimum_size.x=100;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(button);targets[set_id][slot]=button
  button.set_drag_forwarding(Callable(),func(_pos,data):return can_drop(data),func(_pos,data):assign(set_id,data,slot))
