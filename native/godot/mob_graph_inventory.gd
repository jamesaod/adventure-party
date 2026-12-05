extends Node
# Standalone UI over the original inventory hand rule and browser loadout module.
var editor:Control
var feedback:Label
var sample_result:VBoxContainer
var loadout_catalog:Array=[]
const LOCATIONS=[["main-hand","Right hand"],["off-hand","Left hand"],["back","On back"],["inventory","In inventory"]]
func query(data:Dictionary):return JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify(data)))
func handles(spec:Dictionary)->bool:
 var path:Array=spec.get("path",[])
 return (not path.is_empty() and path[0] in ["inventoryItems","weaponLoadouts"]) or spec.get("fields",[]).has(["inventoryItems"])
func node_title(path:Array,value)->String:
 if path.size()==2 and path[0]=="inventoryItems" and value is Dictionary:return item_name(value.get("id",""))+" × "+str(value.get("quantity",1))
 if path.size()==3 and path[0]=="weaponLoadouts" and path[1]=="options" and value is Dictionary:return str(value.get("label","Loadout"))+" · "+str(value.get("weight",0))+"%"
 if path.size()==5 and path[0]=="weaponLoadouts" and path[3]=="items" and value is Dictionary:return item_name(value.get("id",""))+" × "+str(value.get("quantity",1))
 return str(path[-1]).capitalize()
func item_name(id:String)->String:
 for item in editor.catalogs.get("items",[]):
  if item.id==id:return item.name
 return id
func show(spec:Dictionary):
 editor.clear(editor.inspector);editor.controls.clear();editor.editing_tools.fit_enabled=false
 editor.selected=spec
 var path:Array=spec.get("path",[])
 if path.size()==2 and path[0]=="inventoryItems":show_item(path,false);return
 if path.size()==5 and path[0]=="weaponLoadouts" and path[3]=="items":show_item(path,true);return
 if path.size()>=3 and path[0]=="weaponLoadouts" and path[1]=="options":show_loadout(int(path[2]));return
 editor.label(editor.inspector,"Inventory & loadouts",20)
 editor.button(editor.inspector,"Always-carried inventory",func():editor.reveal(["inventoryItems"]))
 show_table()
 if path.is_empty() or path[0]=="inventoryItems":
  editor.label(editor.inspector,"Always carried",18);show_items(["inventoryItems"],false);show_equipment_fields()
 show_feedback()
func show_table():
 var table:Dictionary=editor.document.get("weaponLoadouts",{"enabled":false,"options":[]})
 var enabled:=CheckBox.new();enabled.text="Use a probability table";enabled.button_pressed=table.get("enabled",false);editor.inspector.add_child(enabled);editor.controls.loadouts_enabled=enabled
 enabled.toggled.connect(func(v):
  if editor.client.busy:return
  editor.epoch+=1
  if not editor.document.has("weaponLoadouts"):editor.edit_value(["weaponLoadouts"],{"enabled":v,"options":[]})
  else:editor.edit_value(["weaponLoadouts","enabled"],v)
  refresh_feedback())
 for i in table.get("options",[]).size():
  var row:Dictionary=table.options[i]
  editor.button(editor.inspector,str(row.label)+" · "+str(row.weight)+"%",func():editor.reveal(["weaponLoadouts","options",i]))
 editor.button(editor.inspector,"Add possible loadout",add_loadout)
 editor.button(editor.inspector,"Roll sample loadout",roll_sample)
func add_loadout():
 if editor.client.busy or editor.document.is_empty():return
 var table:Dictionary=editor.document.get("weaponLoadouts",{"enabled":false,"options":[]}).duplicate(true)
 table.options.append({"label":"Loadout "+str(table.options.size()+1),"weight":0,"items":[]})
 editor.epoch+=1;editor.edit_value(["weaponLoadouts"],table);editor.reveal(["weaponLoadouts","options",table.options.size()-1])
func show_loadout(index:int):
 var path:Array=["weaponLoadouts","options",index];var row=editor.value_at(path)
 if not row is Dictionary:show({"path":["weaponLoadouts"]});return
 editor.label(editor.inspector,"Possible loadout",20)
 var name:=LineEdit.new();name.text=row.label;name.max_length=100;editor.inspector.add_child(name);editor.controls.loadout_name=name
 name.text_changed.connect(func(v):editor.edit_value(path+["label"],v))
 editor.editing_tools.numeric("Chance (%)",row.weight,0,100,.1,func(v):editor.edit_value(path+["weight"],v);refresh_feedback())
 show_items(path+["items"],true)
 editor.button(editor.inspector,"Delete loadout…",func():editor.confirm_delete(path))
 editor.button(editor.inspector,"All loadouts",func():editor.reveal(["weaponLoadouts"]))
 editor.button(editor.inspector,"Roll sample loadout",roll_sample);show_feedback()
func show_items(path:Array,optional:bool):
 var rows=editor.value_at(path)
 if rows is Array:
  for i in rows.size():
   var row:Dictionary=rows[i]
   editor.button(editor.inspector,item_name(row.id)+" × "+str(row.quantity)+" · "+str(row.get("location","back")),func():editor.reveal(path+[i]))
 if loadout_catalog.is_empty():loadout_catalog=query({"op":"loadout-catalog"})
 var catalog:Array=loadout_catalog if optional else editor.catalogs.items
 var options:Array=[]
 for item in catalog:options.append([item.id,item.name])
 if options.is_empty():return
 var pick=editor.editing_tools.choice("Catalog item",options,options[0][0],func(_v):pass)
 var quantity=editor.editing_tools.numeric("Add quantity",1,1,9999,1,func(_v):pass)
 editor.button(editor.inspector,"Add to loadout" if optional else "Add to inventory",func():add_item(path,pick.get_item_metadata(pick.selected),int(quantity.value),optional))
func add_item(path:Array,id:String,quantity:int,optional:bool):
 if editor.client.busy:return
 if quantity<1 or quantity>9999:editor.status.text="Quantity must be 1 to 9999.";return
 var existing=editor.value_at(path);var rows:Array=existing.duplicate(true) if existing is Array else []
 # Original add_inventory merges guaranteed items by catalog ID, preserving location.
 if not optional:
  for i in rows.size():
   if rows[i].id!=id:continue
   if int(rows[i].quantity)+quantity>9999:editor.status.text="Maximum quantity is 9999.";return
   rows[i].quantity+=quantity;editor.epoch+=1;editor.edit_value(path,rows);editor.reveal(path+[i]);return
 rows.append({"id":id,"quantity":quantity,"location":"back"})
 editor.epoch+=1;editor.edit_value(path,rows);editor.reveal(path+[rows.size()-1])
func set_location(path:Array,location:String)->bool:
 if editor.client.busy:return false
 var parent:Array=path.slice(0,-1);var rows:Array=editor.value_at(parent)
 if path[0]=="inventoryItems" and not query({"op":"inventory-location","items":rows,"index":path[-1],"location":location}):
  editor.status.text="That hand is already occupied. Move its current item first.";return false
 editor.edit_value(path+["location"],location);refresh_feedback();return true
func show_item(path:Array,optional:bool):
 var row=editor.value_at(path)
 if not row is Dictionary:show({"path":["inventoryItems"]});return
 editor.label(editor.inspector,"Loadout item" if optional else "Always-carried item",20)
 if optional:
  if loadout_catalog.is_empty():loadout_catalog=query({"op":"loadout-catalog"})
  var options:Array=[]
  for item in loadout_catalog:options.append([item.id,item.name])
  if not options.any(func(o):return o[0]==row.id):options.append([row.id,item_name(row.id)])
  editor.editing_tools.choice("Item",options,row.id,func(v):editor.edit_value(path+["id"],v);refresh_feedback())
 else:editor.label(editor.inspector,item_name(row.id),18)
 editor.editing_tools.numeric("Quantity",row.quantity,1,9999,1,func(v):editor.edit_value(path+["quantity"],int(v));refresh_feedback())
 var picker=editor.editing_tools.choice("Starting location",LOCATIONS,row.get("location","back"),func(_v):pass)
 picker.item_selected.connect(func(i):
  if not set_location(path,picker.get_item_metadata(i)):
   for j in picker.item_count:
    if picker.get_item_metadata(j)==editor.value_at(path).get("location","back"):picker.select(j))
 editor.button(editor.inspector,"Delete item…",func():editor.confirm_delete(path))
 editor.button(editor.inspector,"Back to loadout" if optional else "Back to inventory",func():editor.reveal(path.slice(0,-2) if optional else ["inventoryItems"]))
 show_feedback()
func show_equipment_fields():
 editor.label(editor.inspector,"Armor & ammunition",18)
 for key in ["armor","ammo"]:
  var options:Array=[["","None"]]
  for item in editor.catalogs.items:
   if item.get("category","")==key or (key=="ammo" and item.get("category","")=="ammunition"):options.append([item.id,item.name])
  var current:String=editor.document.equipment.get(key,"")
  if not options.any(func(o):return o[0]==current):options.append([current,item_name(current)])
  editor.editing_tools.choice(key.capitalize(),options,current,func(v):editor.edit_value(["equipment",key],v);refresh_feedback())
 editor.editing_tools.numeric("Ammunition quantity",editor.document.equipment.get("quantity",20),0,9999,1,func(v):editor.edit_value(["equipment","quantity"],int(v)))
 editor.label(editor.inspector,"Additional inventory / notes")
 var notes:=TextEdit.new();notes.text=editor.document.equipment.get("inventory","");notes.custom_minimum_size.y=100;editor.inspector.add_child(notes);editor.controls.inventory_notes=notes
 notes.text_changed.connect(func():editor.edit_value(["equipment","inventory"],notes.text))
func show_feedback():
 feedback=editor.label(editor.inspector,"",14);editor.inspector.move_child(feedback,mini(1,editor.inspector.get_child_count()-1));sample_result=VBoxContainer.new();editor.inspector.add_child(sample_result);refresh_feedback()
func refresh_feedback():
 if not is_instance_valid(feedback):return
 var result:Dictionary=query({"op":"loadout-status","draft":editor.document})
 var enabled:bool=editor.document.get("weaponLoadouts",{}).get("enabled",false)
 var text:String=("Total: %.1f%% / 100%%"%float(result.total)) if enabled else "Fixed inventory · probability table disabled"
 for error in result.errors:text+="\n"+str(error)
 feedback.text=text
func roll_sample():
 if editor.client.busy:return
 var result:Dictionary=query({"op":"loadout-sample","draft":editor.document})
 if not result.ok:editor.status.text=result.error;refresh_feedback();return
 if not is_instance_valid(sample_result):show_feedback()
 editor.clear(sample_result);editor.label(sample_result,"Sample · "+str(result.sample.label if result.sample.label!=null else "Fixed inventory"),18)
 for item in result.sample.inventory:editor.label(sample_result,item_name(item.id)+" × "+str(item.quantity)+" · "+str(item.get("location","back")))
 editor.status.text="Sample generated; saved settings unchanged."
