extends HSlider
# Native interaction/render adapter for js/animation-timeline.mjs in embedded V8.
signal model_edited(model:Dictionary,handle_id:String,commit:bool)
signal interaction_started
var model:Dictionary={"segments":[],"events":[]}
var layout:Dictionary={"segments":[],"handles":[],"extent":0,"duration":0,"cursor":0}
var markers:Dictionary={}
var dragging:=""
var initial:Dictionary={}
var seeking:=false
var locked:=false
func _ready():
 custom_minimum_size.y=86;step=0.001;focus_mode=Control.FOCUS_ALL
 for key in ["slider","grabber_area","grabber_area_highlight"]:add_theme_stylebox_override(key,StyleBoxEmpty.new())
 var empty:=ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))
 for key in ["grabber","grabber_highlight","grabber_disabled"]:add_theme_icon_override(key,empty)
 resized.connect(refresh);value_changed.connect(func(_v):refresh())
func query(data:Dictionary)->Variant:
 return JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify(data)))
func set_model(next:Dictionary):
 model=next.duplicate(true);refresh()
func refresh():
 if not is_inside_tree():return
 layout=query({"op":"timeline","model":model,"time":value})
 max_value=maxf(0.001,float(layout.duration))
 var present:Array=[]
 for h in layout.handles:
  present.append(h.id)
  if not markers.has(h.id):
   var button:=Button.new();button.text="IN" if h.kind=="start" else "OUT" if h.kind=="end" else "▼" if h.id=="release" else "▲";button.custom_minimum_size=Vector2(32,24);button.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(button);markers[h.id]=button
   button.gui_input.connect(func(event):marker_input(h.id,event))
  var button:Button=markers[h.id];button.position=Vector2(clampf(float(h.position)/maxf(0.001,layout.extent)*size.x-16,0,maxf(0,size.x-32)),0 if h.kind!="event" else 25);button.tooltip_text=h.label+" · %.3f source seconds"%h.value;button.disabled=locked
 for id in markers.keys():
  if id not in present:markers[id].queue_free();markers.erase(id)
 queue_redraw()
func _draw():
 var extent:float=maxf(0.001,layout.extent);var font:=get_theme_default_font()
 draw_rect(Rect2(0,28,size.x,22),Color("555d65"))
 for s in layout.segments:
  var x:float=(s.offset+s.start/s.speed)/extent*size.x;var width:float=(s.end-s.start)/s.speed/extent*size.x
  draw_rect(Rect2(x,28,width,22),Color(s.color))
 var cursor:float=float(layout.cursor)/extent*size.x;draw_line(Vector2(cursor,25),Vector2(cursor,54),Color.WHITE,2,true)
 for i in 5:draw_string(font,Vector2(clampf(size.x*i/4.0-14,0,maxf(0,size.x-48)),67),"%.2f s"%(extent*i/4.0),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f0deb0"))
 draw_string(font,Vector2(0,83),"Playback %.2f / %.2f s · Full source ruler %.2f s"%[value,layout.duration,layout.extent],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("c5b995"))
func handle(id:String)->Dictionary:
 for h in layout.handles:
  if h.id==id:return h
 return {}
func marker_input(id:String,event:InputEvent):
 if locked:return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  dragging=id;initial=model.duplicate(true);markers[id].grab_focus();accept_event()
 elif event is InputEventKey and event.pressed:
  var h:=handle(id);var delta:float=0.1 if event.shift_pressed else 0.01
  if event.keycode in [KEY_LEFT,KEY_DOWN]:edit(id,h.value-delta,true)
  elif event.keycode in [KEY_RIGHT,KEY_UP]:edit(id,h.value+delta,true)
  elif event.keycode==KEY_HOME:edit(id,h.min,true)
  elif event.keycode==KEY_END:edit(id,h.max,true)
  else:return
  accept_event()
func edit(id:String,source_time:float,commit:bool):
 interaction_started.emit()
 model=query({"op":"edit","model":model,"id":id,"value":source_time});refresh()
 var edited:=handle(id)
 value=query({"op":"source-playback","model":model,"id":edited.segmentId,"value":edited.value})
 model_edited.emit(model.duplicate(true),id,commit)
func pointer_value(position:Vector2)->float:return clampf(position.x/maxf(1,size.x),0,1)*float(layout.extent)
func _gui_input(event:InputEvent):
 if locked or model.segments.is_empty():return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  seeking=event.pressed
  if seeking:interaction_started.emit();grab_focus();value=query({"op":"seek","model":model,"value":pointer_value(event.position)})
  accept_event()
 elif event is InputEventKey and event.pressed:
  if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END]:interaction_started.emit()
  var delta:float=0.1 if event.shift_pressed else 0.01
  if event.keycode==KEY_LEFT:value=maxf(0,value-delta)
  elif event.keycode==KEY_RIGHT:value=minf(max_value,value+delta)
  elif event.keycode==KEY_HOME:value=0
  elif event.keycode==KEY_END:value=max_value
  else:return
  accept_event()
func _input(event:InputEvent):
 if locked:return
 if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and not dragging.is_empty():
  var id:=dragging;dragging="";model=initial;refresh();model_edited.emit(model.duplicate(true),id,true);get_viewport().set_input_as_handled();return
 if event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed):
  var commit:bool=event is InputEventMouseButton
  if not dragging.is_empty():
   var h:=handle(dragging)
   for s in layout.segments:
    if s.id==h.segmentId:edit(dragging,(pointer_value(get_global_transform_with_canvas().affine_inverse()*event.position)-s.offset)*s.speed,commit);break
   if commit:dragging=""
   get_viewport().set_input_as_handled()
  elif seeking:
   value=query({"op":"seek","model":model,"value":pointer_value(get_global_transform_with_canvas().affine_inverse()*event.position)})
   if commit:seeking=false
   get_viewport().set_input_as_handled()
