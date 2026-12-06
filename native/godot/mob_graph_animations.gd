extends Node
var editor:Control
var grid:GridContainer
var slots:Dictionary={}
var drop_targets:Dictionary={}
var weapon_ids:Array=[]
var node_size:=Vector2(1120,700)
func populate(card:GraphNode):
 editor.animation_previews.clear_tiles()
 slots.clear();drop_targets.clear();weapon_ids.clear();editor.weapon_library.targets.clear()
 for child in card.get_children():card.remove_child(child);child.queue_free()
 card.title="Animations";card.resizable=true;card.custom_minimum_size=Vector2(1120,440)
 card.resize_request.connect(func(value):node_size=value;card.size=value;columns(value.x))
 var scroll:=ScrollContainer.new();scroll.custom_minimum_size=Vector2(1100,400);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;card.add_child(scroll)
 var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);scroll.add_child(body)
 grid=GridContainer.new();grid.columns=3;grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;grid.add_theme_constant_override("h_separation",12);grid.add_theme_constant_override("v_separation",12);body.add_child(grid)
 var known:Dictionary={}
 for entry in editor.catalogs.slots:known[str(entry[0])]=str(entry[1])
 var used:Dictionary={}
 for entry in editor.catalogs.slots:
  var key:String=str(entry[0])
  if known.has(key+"-idle") and known.has(key+"-move"):
   weapon_ids.append(key);var panel:=weapon_card(str(entry[1]).trim_suffix(" · Attack"),grid,key)
   for slot in [[key+"-idle","Idle"],[key+"-move","Moving"],[key,"Attack"]]:
    add_slot(panel,slot[0],slot[1],key);used[slot[0]]=true
 # Preserve access to base locomotion, deaths and non-weapon actions.
 editor.label(body,"Other actions",16)
 var remaining:=GridContainer.new();remaining.columns=3;remaining.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(remaining)
 for entry in editor.catalogs.slots:
  if not used.has(str(entry[0])):
   var panel:=weapon_card(str(entry[1]),remaining);add_slot(panel,str(entry[0]),"")
 card.set_slot(0,true,0,Color("d7b66b"),true,0,Color("72c9e8"))
 card.set_deferred("size",node_size);columns(node_size.x)
func columns(width:float):
 if is_instance_valid(grid):grid.columns=4 if width>=1480 else 3
func weapon_card(title:String,parent:Control,set_id:String="")->HBoxContainer:
 var panel:=PanelContainer.new();panel.custom_minimum_size.x=350;panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(panel)
 var style:=StyleBoxFlat.new();style.bg_color=Color("10283f");style.border_color=Color("796e52");style.set_border_width_all(1);style.set_corner_radius_all(4);style.content_margin_left=8;style.content_margin_right=8;style.content_margin_top=8;style.content_margin_bottom=8;panel.add_theme_stylebox_override("panel",style)
 var body:=VBoxContainer.new();panel.add_child(body);var label:=Label.new();label.text=title;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(label)
 if not set_id.is_empty():
  editor.weapon_library.add_targets(body,set_id)
  panel.set_drag_forwarding(Callable(),func(_pos,data):return editor.weapon_library.can_drop(data),func(_pos,data):editor.weapon_library.assign(set_id,data))
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",6);body.add_child(row);return row
func add_slot(parent:HBoxContainer,key:String,title:String,set_id:String=""):
 var body:=VBoxContainer.new();body.custom_minimum_size=Vector2(106,125);body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(body)
 if not title.is_empty():var label:=Label.new();label.text=title;body.add_child(label)
 slots[key]=[]
 var assignments:Array=editor.document.assignments.get(key,[])
 if assignments.is_empty():
  var empty:=PanelContainer.new();empty.custom_minimum_size.y=100;body.add_child(empty)
  var style:=StyleBoxFlat.new();style.bg_color=Color("0c1d2b");style.border_color=Color("496074");style.set_border_width_all(1);empty.add_theme_stylebox_override("panel",style)
 for i in assignments.size():
  var assignment:Dictionary=assignments[i];var name:String=str(assignment.get("clipId",""))
  for clip in editor.document.clips:
   if clip.id==assignment.get("clipId",""):name=str(clip.name);break
  editor.animation_previews.add_tile(body,assignment,set_id)
  var button:=Button.new();button.text=name;button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;button.custom_minimum_size=Vector2(106,48);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(button);slots[key].append(button)
  button.pressed.connect(func():
   if editor.client.busy:return
   editor.clear(editor.inspector)
   editor.play_assignment(assignment)
   editor.editing_tools.show_assignment(["assignments",key,i]))
 drop_targets[key]=body
 forward_drop(body,key,set_id)

func forward_drop(control:Control,key:String,set_id:String):
 if control is VBoxContainer:control.mouse_filter=Control.MOUSE_FILTER_STOP
 control.set_drag_forwarding(Callable(),func(_position,data):return editor.animation_library.can_drop(data) or (not set_id.is_empty() and editor.weapon_library.can_drop(data)),func(_position,data):
  if data.get("type")=="mob-weapon":editor.weapon_library.assign(set_id,data)
  else:editor.animation_library.assign(key,data))
 for child in control.get_children():
  if child is Control:forward_drop(child,key,set_id)
